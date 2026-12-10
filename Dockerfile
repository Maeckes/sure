# syntax = docker/dockerfile:1

# Make sure RUBY_VERSION matches the Ruby version in .ruby-version and Gemfile
ARG RUBY_VERSION=3.4.13
FROM registry.docker.com/library/ruby:$RUBY_VERSION-slim AS base

# Rails app lives here
WORKDIR /rails

# Unmodified public bank sort-code directory. Quelle: Deutsche Bundesbank.
ADD --chmod=0644 --checksum=sha256:d692738ab2b9e858d5217d04ec8dc3070051b2c48adf64c7cf9dd24be005d951 https://www.bundesbank.de/resource/blob/926192/f59abcdcf30c13019223134473b74fe8/472B63F073F071307366337C94F8C870/blz-aktuell-csv-data.csv /opt/fints-bank-directory.csv

# Install base packages
# poppler-utils provides pdftoppm, required for the PDF vision processing path
#
# The PostgreSQL client comes from the PostgreSQL apt repository rather than
# Debian, which only carries one major version. bin/sure-backup needs pg_dump
# to be at least as new as the database server, and a newer client can still
# back up older servers. Keep PG_CLIENT_MAJOR at or above the newest server
# version in compose.example.yml.
ARG PG_CLIENT_MAJOR=18
RUN apt-get update -qq \
    && apt-get install --no-install-recommends -y ca-certificates curl libvips libyaml-0-2 procps libjemalloc2 poppler-utils python3 \
    && install -d /usr/share/postgresql-common/pgdg \
    && curl -fsSL -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc https://www.postgresql.org/media/keys/ACCC4CF8.asc \
    && . /etc/os-release \
    && echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main" > /etc/apt/sources.list.d/pgdg.list \
    && apt-get update -qq \
    && apt-get install --no-install-recommends -y "postgresql-client-${PG_CLIENT_MAJOR}" \
    && rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Set production environment
ARG BUILD_COMMIT_SHA
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development" \
    BUILD_COMMIT_SHA=${BUILD_COMMIT_SHA} \
    FINTS_PYTHON="/opt/fints-venv/bin/python"

# Throw-away build stage to reduce size of final image
FROM base AS build

# Install packages needed to build gems
RUN apt-get update -qq \
    && apt-get install --no-install-recommends -y build-essential libpq-dev git pkg-config libyaml-dev python3-venv \
    && rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Install the fully pinned FinTS runtime in an isolated environment. Credentials
# and TANs are passed to the worker over stdin at runtime, never during the build.
COPY services/fints_worker/requirements.lock /tmp/fints-requirements.lock
RUN python3 -m venv /opt/fints-venv \
    && "${FINTS_PYTHON}" -m pip install --no-cache-dir --no-deps -r /tmp/fints-requirements.lock \
    && rm /tmp/fints-requirements.lock

# Install application gems
COPY .ruby-version Gemfile Gemfile.lock ./
RUN bundle install \
    && rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git \
    && bundle exec bootsnap precompile --gemfile -j 0

# Copy application code
COPY . .

# Precompile bootsnap code for faster boot times
RUN bundle exec bootsnap precompile -j 0 app/ lib/

# Precompiling assets for production without requiring secret RAILS_MASTER_KEY
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

# Final stage for app image
FROM base

# Run and own only the runtime files as a non-root user for security
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash
USER 1000:1000

# Copy built artifacts: gems, application
COPY --chown=rails:rails --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --chown=rails:rails --from=build /opt/fints-venv /opt/fints-venv
COPY --chown=rails:rails --from=build /rails /rails

# Entrypoint prepares the database.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Start the server by default, this can be overwritten at runtime
EXPOSE 3000
CMD ["./bin/rails", "server"]

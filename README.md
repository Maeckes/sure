[![Ask DeepWiki](https://img.shields.io/badge/Ask-DeepWiki-blue)](https://deepwiki.com/we-promise/sure)
[![View performance data on Skylight](https://badges.skylight.io/typical/s6PEZSKwcklL.svg)](https://oss.skylight.io/app/applications/s6PEZSKwcklL)
[![Dosu](https://raw.githubusercontent.com/dosu-ai/assets/main/dosu-badge.svg)](https://app.dosu.dev/a72bdcfd-15f5-4edc-bd85-ea0daa6c3adc/ask)
[![Pipelock Security Scan](https://github.com/we-promise/sure/actions/workflows/pipelock.yml/badge.svg)](https://github.com/we-promise/sure/actions/workflows/pipelock.yml)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/we-promise/sure/main/docs/screenshots/dashboard-dark.webp">
  <img alt="The Sure dashboard in two columns (cashflow, net worth, spending and outflows) beside the AI assistant answering a question about savings" src="https://raw.githubusercontent.com/we-promise/sure/main/docs/screenshots/dashboard-light.webp">
</picture>

<p align="center">
  <!-- Keep these links. Translations will automatically update with the README. -->
  <a href="https://readme-i18n.com/de/we-promise/sure">Deutsch</a> | 
  <a href="https://readme-i18n.com/es/we-promise/sure">Español</a> | 
  <a href="https://readme-i18n.com/fr/we-promise/sure">Français</a> | 
  <a href="https://readme-i18n.com/ja/we-promise/sure">日本語</a> | 
  <a href="https://readme-i18n.com/ko/we-promise/sure">한국어</a> | 
  <a href="https://readme-i18n.com/pt/we-promise/sure">Português</a> | 
  <a href="https://readme-i18n.com/ru/we-promise/sure">Русский</a> | 
  <a href="https://readme-i18n.com/zh/we-promise/sure">中文</a>
</p>

# Sure: The personal finance app for everyone

<b>Get
involved: [Discord](https://discord.gg/36ZGBsxYEK) • [Website](https://sure.am) • [Issues](https://github.com/we-promise/sure/issues)</b>

> [!IMPORTANT]
> This repository is a community fork of the now-abandoned Maybe Finance project. <br />
> Learn more in their [final release](https://github.com/maybe-finance/maybe/releases/tag/v0.6.0) doc.

## Backstory

The [Maybe Finance](https://github.com/maybe-finance/maybe) (archived/abandoned repo) team spent most of 2021–2022 building a full-featured personal finance and wealth management app. It even included an “Ask an Advisor” feature that connected users with a real CFP/CFA — all included with your subscription.

The business end of things didn't work out, and so they stopped developing the app in mid-2023.

After spending nearly $1 million on development (employees, contractors, data providers, infra, etc.), the team open-sourced the app. Their goal was to let users self-host it for free — and eventually launch a hosted version for a small fee.

They actually did launch that hosted version … briefly.

That also didn’t work out — at least not as a sustainable B2C business — so now here we are: hosting a community-maintained fork to keep the codebase alive and see where this can go next.

Join us!

## Hosting Sure

Sure is a fully working personal finance app that can be [self hosted with Docker](docs/hosting/docker.md).
Sure can be accessed from a browser, the macOS desktop app, the mobile app, API
clients, and LLM agents. See [Sure Clients](docs/clients.md) for an overview.

### FinTS in this fork (Docker)

To get update notifications, select **Watch → Custom → Releases** in this
repository. FinTS releases are announced after the Docker image is published.
When preparing a Sure upgrade or an important FinTS fix, update the version
or revision in [the FinTS release notes](docs/fints-release.md). Documentation
changes can leave that heading unchanged.

1. Copy the [Docker Compose example](compose.example.yml) to `compose.yml`
   and follow the [Docker setup guide](docs/hosting/docker.md). Set the image
   for both `web` and `worker` to `ghcr.io/maeckes/sure:feature-fints`.
   Use the same image for the optional `backup` service if enabled.
   The FinTS worker comes with the image.
2. Set `FINTS_PRODUCT_ID` in your local `.env` to your full 25-character
   [registered FinTS product identifier](https://www.fints.org/de/hersteller/produktregistrierung).
   Add `FINTS_PRODUCT_ID: ${FINTS_PRODUCT_ID}` to the shared Rails environment
   block used by both services. Keep `SELF_HOSTED: "true"` and configure
   [Active Record encryption](docs/hosting/docker.md#encrypting-sensitive-data).
   Preserve existing keys when upgrading and keep your `.env` out of Git.
   Then run `docker compose pull web worker` and `docker compose up -d`.
3. In Sure, open **Bank sync → FinTS → Add FinTS connection**. The image
   includes the current German bank sort-code directory (Quelle: Deutsche
   Bundesbank, effective 7 December 2026). Search by bank name or BLZ and select
   a result. Sure fills in the bank name, BLZ, and the FinTS endpoint when known.
   The BLZ directory also lists institutions without FinTS. For an unknown
   bank, choose **Add another bank** and
   enter its name, eight-digit BLZ, and official HTTPS FinTS endpoint.
   Enter your bank user ID, PIN, and customer ID if your bank requires it.
   Save, select **Discover accounts**, and link the accounts you want to sync.

ING checking, savings, and depot holdings were tested live. Compatibility with
other banks depends on the FinTS operations and TAN methods available for
your account. The [Subsembly directory](https://subsembly.com/banken.html)
lists BLZs and TAN methods. Obtain the endpoint from your bank before entering
credentials. Enable Banking can be used alongside FinTS.

Optional: To supplement the built-in sort-code directory, save the Subsembly page as HTML and optionally save
[HBCI4Java's `blz.properties`](https://raw.githubusercontent.com/hbci4j/hbci4java/master/src/main/resources/blz.properties).
Mount your local files read-only on the `web` service and configure their paths:

```yaml
    volumes:
      # Keep the existing storage mount.
      - ./fints-banks.html:/rails/fints-banks.html:ro
      - ./blz.properties:/rails/fints-endpoints.properties:ro
    environment:
      <<: *rails_env
      FINTS_BANK_DIRECTORY_HTML: /rails/fints-banks.html
      FINTS_BANK_ENDPOINTS_PROPERTIES: /rails/fints-endpoints.properties
```

Sure searches by bank name or BLZ. It suggests an endpoint only when the BLZ
and BIC match a single HTTPS FinTS 3.0 address. Verify directory suggestions
with your bank. If the endpoint is missing, enter it manually before saving.

## Forking and Attribution

This FinTS fork is based on Sure, which originated from Maybe Finance.
It is **not affiliated with or endorsed by Maybe Finance Inc.**

See the [AGPLv3 license](LICENSE) included in this repository.
You’re free to fork it under the AGPLv3 license — but we’d love it if you stuck around and contributed here instead.

To stay compliant and avoid trademark issues:

- Be sure to include the original [AGPLv3 license](https://github.com/maybe-finance/maybe/blob/main/LICENSE) and clearly state in your README that your fork is based on Maybe Finance but is **not affiliated with or endorsed by** Maybe Finance Inc.
- "Maybe" is a trademark of Maybe Finance Inc. and therefore, use of it is NOT allowed in forked repositories (or the logo)

## Performance Issues

With data-heavy apps, inevitably, there are performance issues. We've set up a public dashboard showing the problematic requests seen on the demo site, along with the stacktraces to help debug them.

[https://www.skylight.io/app/applications/s6PEZSKwcklL/recent/6h/endpoints](https://oss.skylight.io/app/applications/s6PEZSKwcklL/recent/6h/endpoints)

Any contributions that help improve performance are very much welcome.

## Local Development Setup

**If you are trying to _self-host_ the app, [read this guide to get started](docs/hosting/docker.md).**
Download the compose files from the [latest release](https://github.com/we-promise/sure/releases/latest), as the guide does. The `compose.example*.yml` files on `main` follow development and can need a newer image than the `stable` one.

The instructions below are for developers to get started with contributing to the app.

### Requirements

- See `.ruby-version` file for required Ruby version
- PostgreSQL >9.3 (latest stable version recommended)
- Redis > 5.4 (latest stable version recommended)

### Getting Started
```sh
cd sure
cp .env.local.example .env.local
bin/setup
bin/dev

# Optionally, load demo data
rake demo_data:default
```

Visit http://localhost:3000 to view the app.

If you loaded the optional demo data, log in with these credentials:

- Email: `user@example.com`
- Password: `Password1!`

For further instructions, see guides below.

### Setup Guides

- [Mac dev setup](https://github.com/we-promise/sure/wiki/Mac-Dev-Setup-Guide)
- [Linux dev setup](https://github.com/we-promise/sure/wiki/Linux-Dev-Setup-Guide)
- [Windows dev setup](https://github.com/we-promise/sure/wiki/Windows-Dev-Setup-Guide)
- Dev containers - visit [this guide](https://code.visualstudio.com/docs/devcontainers/containers)

### One-click Install

Render expects each button target branch to have a `render.yaml` at the repository root. The branch-ready Blueprint files live in `branches/<branch-name>/render.yaml` in a separate repo and can be copied to each corresponding branch root.

| Option | What it deploys | `latest` | `stable` |
| --- | --- | --- | --- |
| **Sure - No AI** | Sure web, Sidekiq worker, Render Postgres, and Render Key Value. AI tokens are intentionally blank. | [![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/we-promise/sure-render-templates/tree/sure-no-ai-latest) | [![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/we-promise/sure-render-templates/tree/sure-no-ai) |
| **Sure - Simple AI** | Sure with OpenAI-backed AI settings, pgvector-ready Postgres, Sidekiq, and Render Key Value. Render prompts for the OpenAI token. | [![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/we-promise/sure-render-templates/tree/sure-simple-ai-latest) | [![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/we-promise/sure-render-templates/tree/sure-simple-ai) |
| **Sure - External AI** | Sure with external assistant settings plus AlphaClaw, which manages the OpenClaw gateway on Render. | [![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/we-promise/sure-render-templates/tree/sure-external-ai-latest) | [![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/we-promise/sure-render-templates/tree/sure-external-ai) |

[![Run on PikaPods](https://www.pikapods.com/static/run-button.svg)](https://www.pikapods.com/pods?run=sure)

[![Deploy on Hostim](https://hostim.dev/img/deploy-button.svg)](https://console.hostim.dev/dashboard?preview=1&modal=1&template=sure)

## License and Trademarks

Maybe and Sure are both distributed under
an [AGPLv3 license](https://github.com/we-promise/sure/blob/main/LICENSE).
- "Maybe" is a trademark of Maybe Finance, Inc.
- "Sure" is not, and refers to this community fork.

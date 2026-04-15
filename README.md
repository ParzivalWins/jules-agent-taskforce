# Jules Agent Taskforce

An autonomous six-agent orchestration framework running on [Google Jules](https://jules.google.com), architected to cover the full product development lifecycle — from market research to deployment — with minimal human intervention.

## Agent Constellation

| Agent | Role | Schedule | Key MCPs |
|---|---|---|---|
| **Research** | WatchOS market analysis vs. Linear backlog | Weekly (Mon 09:00 UTC) | Linear, Google Search |
| **PM** | Technical debt governance + dependency audit | Continuous + Nightly | Linear |
| **Dev** | UI generation + database scaffolding | On-demand (Linear trigger) | Stitch, Neon, Context7 |
| **QA** | iOS/WatchOS/web verification + self-healing CI | PR webhook | Render, Google Search |
| **News** | AI intelligence briefing (a16z, podcasts) | Daily (08:00 UTC) | Google Search, RSS |
| **Shopping** | Price trend analytics with σ-threshold alerts | 4× daily | Google Search, Neon |

## Architecture

```
AGENTS.md                      ← Global constitution (always loaded)
.jules/skills/<agent>/SKILL.md ← Progressive-disclosure task procedures
research-briefs/               ← News + research outputs (committed by agents)
price-data/                    ← Shopping agent alerts and trend reports
src/                           ← Application source
```

The framework uses a **hybrid context governance** model:
- **`AGENTS.md`** (repo root): always-on global rules, security boundaries, and agent hierarchy
- **`SKILL.md` files**: loaded on-demand — only the YAML frontmatter (~80 tokens) loads at session start; full instructions load when the skill is triggered

## MCP Integration Map

| MCP | Agents | Purpose |
|---|---|---|
| Linear | Research, PM, Dev, QA | Issue read/write, sprint management |
| Google Stitch | Dev | UI/component generation |
| Neon | Dev, Shopping | Branched schema migrations, price history DB |
| Google Search | Research, QA, News, Shopping | Web extraction, market data |
| Context7 | Dev, QA | Live library documentation |
| Render | QA | Preview deployments + self-healing CI loop |

## Setup

### 1. Connect MCPs in Jules Settings
In Jules → Settings → Integrations, connect:
- **Linear**: paste your Linear API key
- **Stitch**: paste your Google Cloud API key with Stitch API enabled
- **Neon**: authenticate via OAuth or API key
- **Render**: paste your Render API key (required for QA self-healing loop)

### 2. Configure Scheduled Tasks
In Jules → Scheduled Tasks, create:

| Task Name | Prompt | Cron |
|---|---|---|
| Research Weekly | `Run the research skill: analyze Linear backlog vs. WatchOS market trends` | `0 9 * * 1` |
| PM Dependency Audit | `Run the pm skill: nightly dependency audit` | `0 2 * * *` |
| AI News Briefing | `Run the news skill: daily AI intelligence briefing` | `0 8 * * *` |
| Shopping Scan | `Run the shopping skill: price trend scan` | `0 6,12,18,22 * * *` |

### 3. Configure Shopping Watchlist
Edit `price-data/watchlist.json` with the products you want to monitor.

### 4. Enable PR Webhooks for QA
Ensure Jules has webhook access to this repo so the QA agent triggers automatically on PR open/synchronize events.

## Security Model
- All agents run in **ephemeral Jules VMs** — no cross-session persistence outside this repo and connected MCPs
- Actions requiring human approval are gated by `requirePlanApproval: true` — see `AGENTS.md` for the full list
- The Shopping Agent **never executes purchases**
- The QA Agent **never merges PRs** — human approval is always required for merges to `main`

## Output Artifacts
- `/research-briefs/research-YYYY-MM-DD.md` — Weekly market gap analysis
- `/research-briefs/dependency-audit-YYYY-MM-DD.md` — Nightly dependency health
- `/research-briefs/ai-news-YYYY-MM-DD.md` — Daily AI intelligence briefing
- `/price-data/alerts-YYYY-MM-DD.md` — Price drop alerts
- `/price-data/trend-report-YYYY-MM-DD.md` — Daily price trend summary

## References
- [Google Jules](https://jules.google.com)
- [Model Context Protocol (MCP)](https://modelcontextprotocol.io)
- [AGENTS.md Standard](https://agents.md)

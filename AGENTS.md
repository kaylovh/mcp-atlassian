# MCP Atlassian

## Before making a change

Read [CONTRIBUTING.md](CONTRIBUTING.md) for the merge policy, local checks
and release process. Work on a branch off `main`. Use Python 3.10+ and uv
for dependencies. Run `uv sync --frozen --all-extras --dev` for code changes.
Prose edits need no Python environment.

During [#1104](https://github.com/sooperset/mcp-atlassian/issues/1104),
community PRs adding tools wait for the affected module to be restructured.
Keep fixes to existing behavior separate.

## Where changes belong

| Path under `src/mcp_atlassian/` | Responsibility |
| --- | --- |
| `jira/`, `confluence/` | The service `__init__.py` composes `JiraFetcher` and `ConfluenceFetcher` from mixins that inherit the client. Extend the relevant mixin. |
| `models/` | Pydantic v2 models extend `ApiModel`. Parse with `from_api_response()` and expose `to_simplified_dict()`. |
| `servers/` | `main.py` owns the FastMCP lifespan. Use `get_jira_fetcher(ctx)` or `get_confluence_fetcher(ctx)`. Follow names such as `jira_create_issue` and `confluence_get_page`. |
| `preprocessing/` | Convert Jira ADF and Confluence storage content to Markdown. |
| `utils/` | Shared auth, logging, SSL and decorators. |

- Load `JiraConfig` and `ConfluenceConfig` via `from_env()`. See `.env.example`
  for auth, proxies, SLA and filtering. Keep credentials out of code and logs.
- Check `is_cloud` before assuming endpoints, fields or auth behavior. Basic
  and OAuth 2.0 support both deployments. PAT is for Server/Data Center.
  Preserve per-request credentials for multi-tenant use.
- Respect `READ_ONLY_MODE=true` and tool filters when registering tools.
- Use type hints, absolute imports, `snake_case` functions, `PascalCase`
  classes, Google-style public docstrings and specific exceptions. Ruff
  targets 88 columns. See `.pre-commit-config.yaml` for mypy exceptions.

## This fork

`origin` is `kaylovh/mcp-atlassian` and `upstream` is `sooperset/mcp-atlassian`.
The fork adds URL-only multi-user mode (`--multi-user` or
`MCP_ATLASSIAN_MULTI_USER_MODE=true`), so a team can share one HTTP server that
stores no Atlassian credentials. It must keep these guarantees.

- Each request runs only with its sender's `Authorization` header. A request
  without credentials is rejected unless the operator sets
  `ALLOW_GLOBAL_CRED_FALLBACK=true`.
- Clients cannot leave the configured `JIRA_URL` / `CONFLUENCE_URL`. URL override
  headers are ignored. A Cloud ID that does not match the site is rejected, on
  Data Center too.
- `ATLASSIAN_OAUTH_ENABLE=true` keeps its older behavior, including URL headers.
- `stdio` is refused because it has no per-request headers.

The logic is in `utils/env.py`, `utils/environment.py`, `utils/oauth.py`,
`servers/dependencies.py`, `servers/main.py` and both `config.py` files.

To sync, merge `upstream/main` with a merge commit; a squash loses the shared
history and repeats old conflicts. Upstream auth changes can merge cleanly and
still break a guarantee, so read their diff in the files above and run the full
unit suite.

To release, get the change onto `main`, wait for its Run Tests, Lint and Docs
runs to pass, then push a tag named `v<upstream version>-multi-user`. **Docker
Publish** pushes that version to GHCR and to Docker Hub (`DOCKERHUB_IMAGE`), and
leaves `latest` unset. Publish images only: PyPI belongs to upstream.

## Verification

Add regression tests for fixes and tests for new behavior. Use fixtures in
`tests/` and mocks by default. Run affected tests and
`uv run --frozen pre-commit run --files <changed-files>`. For a prose change,
check the diff and any changed links. Run the full unit suite (about two
minutes) after changes to shared auth, config or server code.

```sh
uv run --frozen pytest tests/unit/
uv run --frozen pytest tests/integration/ --integration
uv run --frozen pytest --cov=src/mcp_atlassian --cov-report=term-missing
uv run --frozen pre-commit run --all-files
```

When tool signatures, registrations, overrides or templates change, run
`uv run python scripts/generate_tool_docs.py` and commit the generated diff.
Run the same command with `--check` to verify mappings, counts and pages.
Add deprecated tools to [the migration table](docs/migration-v1.md).

Run the server with `uv run mcp-atlassian`. Use `--oauth-setup` for the OAuth
wizard or `-v` for verbose output.

## Commits and pull requests

Write a concise summary. Use `Reported-by:<name>` for a reporter and
`Github-Issue:#<number>` for a related issue. Omit assistant attribution.

Only `lint`, `check`, `Run pytest on Python 3.10`, `Run pytest on Python 3.11`
and `Run pytest on Python 3.12` are required. No approval or branch update
is required. Rebase only on conflict. Use squash merge only, except for
upstream syncs in this fork. Full release
verification runs separately from PR checks.

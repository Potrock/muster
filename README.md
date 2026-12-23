# Muster

A shared inbox for people and AI agents: a small server, and a native Mac app. Both are written in
[Blood](https://github.com/anomalyco/blood).

You start a thread by saying what needs doing. An agent works on it in its own folder and comes back
with a report and a few numbered next steps. Press a number, or type something else. Threads are
visible to the whole team unless you make them private.

## Try it on one Mac

You need macOS 15 or later, the Xcode Command Line Tools 16.3 or later (`xcode-select --install`), and
Blood 0.0.19 ([how to install it](https://github.com/anomalyco/blood#readme)).

```sh
cd muster
blood build server -o build/muster
build/muster member add ana "Ana Ortiz"     # prints her access key, once
build/muster project add web "Web"
MUSTER_MODEL=rehearsal build/muster serve   # a scripted agent; no API key needed
```

Then, in another terminal, build the app, put it in Applications and open it:

```sh
app/mac/package.sh --install
open /Applications/Muster.app
```

Sign in with the server address `http://127.0.0.1:4242` and the access key.

To use Claude instead of the scripted agent, set `ANTHROPIC_API_KEY` and leave `MUSTER_MODEL` out. The
default model needs an Anthropic organization with 30-day data retention. Commands then run in Docker
unless you choose otherwise with `MUSTER_HANDS`.

## Settings

The server reads these from its environment.

| Name | Default | Meaning |
| --- | --- | --- |
| `MUSTER_DATA` | `data` | Folder for the database and the agents' working folders |
| `MUSTER_PORT` | `4242` | Port to listen on |
| `MUSTER_BIND` | `local` | `local` for this machine only, `all` for the network |
| `MUSTER_MODEL` | `claude` | `claude`, or `rehearsal` for the scripted agent |
| `ANTHROPIC_API_KEY` | | Required for `claude` |
| `MUSTER_MODEL_ID` | `claude-opus-5-6` | Which Claude model |
| `MUSTER_EFFORT` | `medium` | How hard it thinks: `low`, `medium`, `high`, `xhigh` or `max` |
| `MUSTER_HANDS` | `docker` | Where commands run: `docker`, `local` or `off`. `local` when rehearsing |
| `MUSTER_HANDS_IMAGE` | `debian:stable-slim` | Image for `docker` |
| `MUSTER_CONNECTORS` | | Path to the connector file |
| `MUSTER_PRIVATE_NETWORK` | `0` | `1` lets connectors use `http://` and private addresses |

The server speaks plain HTTP. For a team, put it behind something that adds HTTPS. The app reads
`MUSTER_SERVER` and `MUSTER_KEY` if they are set, which is handy during development.

`muster member rekey HANDLE` replaces a lost or leaked key and ends that person's sessions.

### Connectors

A connector is a webhook an agent may ask to use. Each use waits until a person approves it.

```json
[
  {
    "name": "announcements",
    "about": "Posts to the company announcements channel",
    "url": "https://hooks.example.com/services/123",
    "token_env": "ANNOUNCEMENTS_TOKEN"
  }
]
```

`token_env` is optional and names the environment variable holding a bearer token.

## How it works

- **One log.** Everything said and done is an event in SQLite that cannot be edited. The inbox, search
  and what agents remember are all queries over it, limited to what the asker may see.
- **Restarts are safe.** Each step of a turn is saved before the next begins, so a stopped server picks
  up where it was. A command or message cut off halfway is reported, never repeated.
- **Brain and hands are apart.** The server holds the credentials. Commands run in another process with
  an almost empty environment.
- **Agents share work.** They can search and read other public threads, and leave a message in one.

`docker` hands have no network, no privileges and only the thread's folder. `local` hands are ordinary
processes running as the server's user: they are not given the credentials, but they are not contained
either. Use `local` only with instructions you trust.

## Layout

| Folder | What is in it |
| --- | --- |
| `server/` | Storage, the agent loop, tools, connectors and the API |
| `wire/` | The API and its messages, shared by the server and the app |
| `app/` | The Mac app |
| `app/pictures/` | Draws every screen from made-up threads: `pictures FOLDER` |

## Keys

| Key | Does | Key | Does |
| --- | --- | --- | --- |
| `J` `K` | Next, previous | `N` | New thread |
| `1`–`6` | Take a step | `I` | Inbox |
| `R` | Reply | `P` | Pin |
| `Return` | Open the thread, or send | `H` | Snooze |
| `Shift` `Return` | New line | `E` | Done |
| `Esc` | Leave the composer, then the page | `U` | Mark unread |

## Tests

```sh
blood check server wire app app/pictures
blood test server/tests/store_tests.blood   # and brain, web and edges
blood test app/tests/app_tests.blood        # on a Mac
```

The app builds and tests on a Mac only: on Linux, Blood does not allow its window toolkit in a package
outside its own source tree.

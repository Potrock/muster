# Muster

A shared inbox for people and the coding agents you already use: Claude Code, Codex and Antigravity. It is
a small server that runs them, a native Mac app and an iPhone app, all written in
[Blood](https://github.com/anomalyco/blood).

You start a thread by saying what needs doing. An agent works on it in its own folder and comes back
with a report and a few numbered next steps. Press a number, or type something else. Threads are
visible to the whole team unless you make them private.

[DIRECTION.md](DIRECTION.md) says what we are trying to build, and why.

## Try it on one Mac

You need macOS 15 or later, the Xcode Command Line Tools 16.3 or later (`xcode-select --install`),
Blood 0.0.23 ([how to install it](https://github.com/anomalyco/blood#readme)), and at least one of the
agents [below](#agents), signed in.

```sh
git clone https://github.com/Potrock/muster.git
cd muster
blood pkg fetch                             # downloads the packages it uses
blood build server -o build/muster
build/muster member add ana "Ana Ortiz"     # prints her access key, once
build/muster project add web "Web"
build/muster serve
```

Then, in another terminal, build the app, put it in Applications and open it:

```sh
app/mac/package.sh --install
open /Applications/Muster.app
```

Sign in with the server address `http://127.0.0.1:4242` and the access key.

## On an iPhone

The iPhone app does what the Mac app does: the inbox with its next steps and approvals, threads, new work
and the model for it, search, schedules, projects, the board and tasks. It is not in the App Store. You build it on a Mac with
Xcode and put it on your own iPhone, with iOS 17.4 or later.

1. Do the steps above once, so that Blood and the packages are there.
2. Open `phone/ios/Muster.xcodeproj` in Xcode. Under **Signing & Capabilities**, choose your team, which can
   be a free Apple account. If Apple says the identifier is taken, change it to one of your own.
3. Connect the iPhone, choose it at the top and press **Run**. The first time, iOS asks you to turn on
   Developer Mode, and with a free account to trust yourself as a developer in Settings.

With a free account the app stops opening after 7 days, until you press Run again. From the terminal, the
same is `MUSTER_TEAM=ABCDE12345 phone/ios/package.sh --install`. `phone/ios/package.sh --simulator` opens it
in a simulator.

**On an iPhone Duo** the cover shows one page at a time, with the bar down the right edge under the clock.
Unfolded there are two: the list in a third of the width, and what is open next to it, or above it while the
phone stands half open like a laptop. Folding keeps what is open, how far it was scrolled and what is being
typed. Folding was tried in the simulator, not yet on a real Duo.

**With iOS 26 or later**, the bars, the round buttons and the box you type in are Liquid Glass. Pages and sheets
stay solid. Before that, or with Reduce Transparency on, everything is solid.

**To connect it, scan a code.** In the Mac app, press the phone next to your name. Point the iPhone's camera at
the code, or press **Scan code** in Muster on the phone. The code works once, for five minutes, and stops
working when you close the sheet. You can also type the server's address and your access key.

**The server has to be within reach.** `127.0.0.1` on the phone is the phone. For a server on your own Mac,
the easy way is Tailscale on both. The sheet with the code finds it, and offers to lead your phone to the
server with `tailscale serve`, which only devices in your Tailscale network can use.
`tailscale serve --tcp=4242 off` undoes that. Without Tailscale, use a server with an `https://` address, or
let a server on your Mac listen to the network at home with `MUSTER_BIND=all`. The app accepts plain `http://`
only for addresses on a local or private network.

**Without more, notifications come from the phone itself.** While the app is open, and for about 25 seconds
after you leave it, news arrives at once. After that, iOS decides when the app may look, which can take from
minutes to hours, and it never does after you swipe the app away. Do not count on them for something urgent.

### Notifications from the server

The server can send them through Apple instead, so that they also arrive when the app is closed. That needs
a paid Apple Developer membership. A free account cannot sign an app for push, so there everything stays as
described above.

1. On [developer.apple.com](https://developer.apple.com/account/resources), under **Certificates, Identifiers
   & Profiles**, open **Identifiers** and look for the app's identifier. If it is missing, press **+**, choose
   **App IDs** and **App**, and register it. Turn on **Push Notifications** for it.
2. Open **Keys**, press **+**, name the key, tick **Apple Push Notifications service (APNs)** and press
   **Configure**. Choose both sandbox and production if Apple offers it, and a key for the whole team. You
   can download the `.p8` file only once. Keep it outside the repository, readable only by you.
3. Start the server with the file's path, the key ID that Apple shows next to the key, and your team ID from
   **Membership details**. It says in one line whether notifications are on:

   ```sh
   MUSTER_APNS_KEY=/path/to/AuthKey.p8 MUSTER_APNS_KEY_ID=ABC123DEFG MUSTER_APNS_TEAM=ABCDE12345 muster serve
   ```

4. Build the app with push: `MUSTER_PUSH=1 MUSTER_TEAM=ABCDE12345 phone/ios/package.sh --install`. In Xcode,
   the line for it is in `phone/ios/Muster/Muster.xcconfig` and goes in `Local.xcconfig`, which git ignores.
   Then sign in on the phone and allow notifications.

An app from Xcode is reached at Apple's sandbox, and one from TestFlight or the App Store at its production
service. The phone says which it is, so one server can have both. The app for the simulator can always ask
for push. Whoever uses another identifier sets `MUSTER_APNS_APP`.

**What Apple gets to see.** For a shared thread or a topic: its title and the first line of what is new, up
to 160 characters. For a private thread only "Something needs you". With `MUSTER_PUSH_TEXT=off` that is all
it ever says. **Allow** and **Decline** are on a notification only when it shows the whole command, and need
the phone to be unlocked. Every other question opens the thread.

You hear of the same things as in the app, a few seconds later, unless you have read or snoozed them by then.
When Apple cannot be reached, the server keeps trying, and after a minute the phone looks for itself again.
This was tried through Apple itself, with an iPhone in the simulator: a question arrived while the app was
closed, and Allow let the agent go on. Notifications also arrive on a real iPhone Duo.

## Projects

A project keeps the threads about one thing together. Anyone can add one, name it, and give it a colour and a
mark: an emoji or two letters. It can also say which model and permission its new threads start with. Whoever
writes a thread can still choose something else.

A project that has code gets a little more, in its settings:

| Setting | Meaning |
| --- | --- |
| Folder | A Git repository on the server. Every new thread gets its own copy of it, a worktree on a branch called `muster/thread-N`, so that threads never get in each other's way |
| Start from | The branch those copies begin at. Empty is the one that is checked out |
| Get the newest first | Fetches that branch from `origin` before each new thread |
| Setup command | Runs once in every new copy before the agent begins, such as `npm install` |
| Commands | Things to run by name in a thread's terminal, such as a server for development or the tests |

Only the first member can change these, or look for a folder on the server, because what they say runs there as
the server's user. `muster project folder web /path/to/repository` sets the folder without an app.

**Archive** puts a thread or a whole project out of the way. Nothing is deleted. A thread comes back by itself
when something happens in it, and **Archive** in the settings brings back the rest. An archived project's
schedules stop. Threads that were quiet for two weeks archive themselves, unless they are pinned or unread. You
can choose another time, or never.

## Agents

Muster has no agent of its own. It runs the coding agents installed on the server's machine, without their
own windows and with your own subscription. You choose a model for a
thread or a schedule, and the agent follows from it.

| Agent | Program | Sign in on the server | How Muster talks to it |
| --- | --- | --- | --- |
| Claude Code | `claude` | `claude auth login` | JSON messages over standard input and output |
| Codex | `codex` | `codex login` | `codex app-server` |
| Antigravity 1.5.1 or later | `agy` | `muster agent sign-in antigravity` | `agy acp`, the Agent Client Protocol |

Install them as the user the server runs as, and start the server again after installing one. Then sign in to
them from the app, or with the command above on the server.

**Signing in from the app.** **Agents**, in the settings of both apps, shows which
agents the server has and whether they are signed in. **Sign in** has the server run the program's own login.
The app opens its page in your browser. Claude Code and Antigravity end with a code to paste into the app, and
Codex gives you a code to enter on its page. The list of models offers the same for every agent nobody is signed
in to, and the button that opens it says so when the chosen model needs it. So does a thread that stopped for
that reason, and then **Try again**. The server's log says `an agent is not signed in`. An attempt ends when you cancel it, after 10 minutes, or when the server stops.

- Only the first member added to the server can sign agents in or out, because everyone's agents work with those
  accounts. The others see where things stand and whom to ask.
- The link and the codes are shown only to the person who began, and are never logged or stored.
- Codex may need device code sign-in turned on in ChatGPT's security settings.
- A real login from the app was made with Antigravity. For Claude Code and Codex, and for signing out, this was
  tested with scripts that play the programs. If one does not work, the command on the server still does.

Claude Code and Codex use the login they already have on that machine. Muster does not pass them an API key
from its own environment unless you name it in `MUSTER_AGENT_ENV`.

Antigravity gets a folder of its own, `antigravity` in the data folder, so its login, settings and
conversations stay apart from the ones in your terminal and editor. Sign in with the same `MUSTER_DATA` as
the server. To use a Gemini API key instead of a Google account, set `GEMINI_API_KEY` and name it in
`MUSTER_AGENT_ENV`.

- **Models.** You choose a model, and the agent that runs it follows from that. The list comes from the
  programs themselves, along with how hard each model can be asked to think and whether it has a fast mode.
  You can change all of it in the middle of a thread, from its next turn on. If that brings in another
  agent, it reads what the thread's log says and goes on in the same folder. Schedules have their own
  choice. Agents called in on the board, and those that watch a channel, use the model they are set to.
- **Permission.** When an agent wants to run a command or change a file, the question shows up in the
  inbox with the whole command or change. Each thread can be allowed more: changes in its folder, or
  everything. A change holds at once, also for an agent that is at work: full access answers the permissions
  it is waiting for. Codex, and agents in a sandbox, keep what they were already allowed until the next turn.
  `MUSTER_AGENT_ACCESS` is what threads start with, and `MUSTER_AGENT_ACCESS_LIMIT` is the most
  anyone can allow. When an agent and not a person starts the turn, it gets no more than threads start with.
  What the program's own settings allow, and what it considers harmless, is not asked about. Claude Code
  refuses full access when the server runs as root.
- **Waiting.** A question can wait for days. After 15 minutes, or sooner when other threads need the
  room, Muster closes the program and resumes the conversation once somebody answers.
- **Questions.** When Antigravity offers a choice of answers, they show up as buttons. The other two are
  asked to leave their questions as next steps.
- **While it works.** Agents hear a message you send mid-turn. Antigravity does so once any question it
  has open is answered. Commands Antigravity leaves running end with its turn.
- **Muster's tools.** Each agent can search the log, message or open threads, ask to use a connector
  and leave next steps.
- **Your code.** A [project](#projects) with a folder gives every new thread its own copy of the repository.
  Without one, threads start in an empty folder.

These agents run as ordinary processes of the server's user, with whatever that user can reach. Give
the server a user of its own if that matters to you, or let them work in [sandboxes](#sandboxes). A personal Claude, ChatGPT or Google plan is for
one person, so for a team, sign in with an account or API key meant for shared use.

Older versions of Muster had an agent built in. Its threads, schedules and watches go to the first agent in
the table above that the server has, which is told what the thread's log says.

## What changed

A thread says how many files its agent changed, and how many lines came and went. Press that to see them:
each file with its changes line by line, and what stayed the same folded away. **Files** shows everything
in the thread's folder: pictures as pictures, the rest as plain text to read. Paths and the branch's name can
be copied.

An agent shows a picture in what it says by writing `![what it shows](path/to/picture.png)`, with a file from its
folder: PNG, JPEG, GIF (the first image), WebP, BMP or SVG. Press it to see it large; on the iPhone you can zoom,
share and save it. A picture is as it is now, not as it was when the agent wrote about it. A large one is made
smaller for the way, to 3 MB. SVG files are drawn by macOS, so a server on Linux says that it cannot show them.
Muster never fetches a picture from the web: it stays a link.

You can show an agent something too. Press the picture button under what you write: on the iPhone it opens your
photos or the camera, on the Mac a window to choose files. Or paste a screenshot, and on the Mac copied files as
well. A message takes up to 8 pictures, and can do without words.

- **The agent sees them in the message itself**, also when you send it while it works: Claude Code, Codex, and
  Antigravity when it says that it takes pictures. Any that would make one message larger than 20 MB it gets
  only as files.
- **It has them as files too,** in `.attachments` in its thread's folder, and is told their names. Git does
  not see that folder, so they never end up in a commit.
- **A picture is made ready on your device:** upright, at most 2000 dots on its longer side and 3 MB. Where and
  with what it was taken is removed. Screenshots stay PNG while they are small enough; the rest becomes JPEG.
- **Whoever can see the thread can see its pictures.** The server keeps them in `attachments` in the data folder,
  and removes what was attached but not sent after a day.
- The board and schedules take words only, and so does a server from before this. The app says so.

- **Everything counts since the branch began**, committed or not, new files too, whichever command made
  them. Files that Git ignores do not count, but you can read them.
- **Whoever can see the thread can see its files**, except those whose names say they hold passwords or keys,
  such as `.env`, `*.pem`, `id_rsa` and `.aws`. Files leaves those out, and Changes only says that they
  changed. A secret in a file with an ordinary name is shown, and so is one that an agent prints in the
  thread. Muster never shows `.git` and never follows a link, and nothing out of the files goes into its log.
- **Looking changes nothing.** Muster compares in a folder of its own, `looks` in the data folder, which
  holds an index and new files' contents. Settings, hooks and filters in the repository are not used, so a
  file that a filter rewrites on checkout can look changed. Git LFS files are compared by their content.
- **Without a repository** there is nothing to compare with, and you can still read the files.
- **Once the folder is gone, or the files are in a sandbox,** you see what was committed and came back. A
  sleeping sandbox is not woken for this.
- **There are limits:** 1,000 changed files, 6,000 lines of one file, and nothing line by line for a file
  over 8 MB. The page says when something is left out. A repository inside the repository is not looked into.

## Terminal and ports

**Terminal**, at the top of a thread in the Mac app, opens a shell in the folder where its agent works, on the
server. It is a real one: colours, `vim` and `less`, the mouse, looking back, copy and paste, `⌘F` to find.
`Esc` belongs to the program in it, so leave with the arrow at the top. What runs goes on when you leave,
close the app or lose the connection, and coming back shows the screen as it is now. A terminal ends when you
end it, when the thread's folder goes away, after a day in which nothing happens in it, and when the server
stops.

**Ports**, next to it, shows what programs in the thread's folder listen on. **Open** opens one in your own
browser, also when the server is somewhere else: the app listens at `127.0.0.1` on your Mac and carries the
connection over its own to the server, as `ssh -L` does. Nothing is published. It stays open until you press
**Stop**, sign out or quit the app. The address on your Mac has a number of its own, not the port's, so that a
page never gets one that another page had. Service workers are turned away for the same reason.

**Who may do this.** A terminal is a shell as the user who runs the server. It can do whatever that user can,
in every folder and not only the thread's, and read Muster's data and the agents' logins. So only the first
member can open terminals and ports. `MUSTER_TERMINALS=everyone` lets every member do it, which makes each of
them as powerful as whoever runs the server, and `off` lets nobody. The server checks this for every
connection and again while it lasts, along with the session and whether the thread is private to someone else.

- Everyone sees only their own terminals. The thread says who opened one and when. What is typed and shown is
  kept in memory only, and never logged or stored.
- A shell gets a short list of the server's environment variables, and none of its settings or keys, nor what
  `MUSTER_AGENT_ENV` passes on to agents.
- A program in a terminal cannot reach your clipboard, open a page or name the window. A link opens when you
  press it with `⌘`, and only a web address. Several lines are pasted without a question only where the
  program can tell that they were pasted.
- Only a port at which programs in that thread's folder listen can be opened, only on the server itself, and
  never Muster's own. What Muster knows of the ports can be two seconds old.
- Ending a terminal ends what runs in it. A program that was told to go on without its terminal stays when you
  leave the shell with `exit`, or when the server is cut off, as it would anywhere else.
- Other computers cannot reach what the app opens on your Mac. Web pages in your browser could, so it answers
  only a browser that came through a link from Muster, which works once and for two minutes, and turns away
  whatever another site asks for. One gap is left: browsers send cookies to every port of `127.0.0.1`. So
  somebody else who is signed in to the same Mac, and gets your browser to visit a port of theirs, could
  open the page too for as long as it is open. And what a thread serves is sent the cookies that other pages
  at `127.0.0.1` or `localhost` have set, such as those of your own tools.

There can be 12 terminals on a server, and 4 for each member in a thread. Only one window shows a terminal
at a time, the last that asked. Ports are for web pages: plain HTTP and WebSockets, not HTTPS or databases,
and a page on one port cannot call another one. A server behind something that adds HTTPS needs it to pass
WebSockets on.

Threads in [sandboxes](#sandboxes) have neither yet, and the iPhone app only shows that somebody opened a
terminal. This was tried on a Mac with the server on the same one. On Linux the server's side was tested in a
container. The app has not been tried with a server far away or behind HTTPS.

## Sandboxes

Agents can work away from the server, each thread on a small machine of its own at
[Vercel Sandbox](https://vercel.com/docs/vercel-sandbox). The agent itself and your subscription login stay
on the server. Its commands and files are in the sandbox.

```sh
export MUSTER_SANDBOX=vercel
export MUSTER_VERCEL_TOKEN=...      # an access token from your Vercel account settings
export MUSTER_VERCEL_TEAM=team_...
export MUSTER_VERCEL_PROJECT=prj_...
```

- **Code goes in, commits come out.** A thread starts from the last commit of the project's repository.
  After each turn, its new commits arrive on the branch `muster/thread-N` there. If somebody else has added
  to that branch or has it checked out, it is left alone, and the commits are under `refs/sandbox/thread-N`.
  Changes that are not committed stay in the sandbox.
- **It sleeps between turns.** The files are still there when the thread goes on. Vercel deletes a sandbox
  that has not been used for 30 days.
- **No logins inside.** Muster puts no token or login in a sandbox, and the copy of the repository has no
  remote. Files that are committed go along, whatever is in them. A sandbox can reach the internet.
- **Permission.** Questions work as they do without sandboxes. With full access, agents do
  not ask. Their commands run in the sandbox. Claude Code still fetches web pages from the server.

Some things are different there:

- Claude Code and Codex can work in a sandbox. Antigravity cannot, and is not offered.
- Claude Code uses Muster's own tools for commands and files. It follows the repository's `CLAUDE.md` or
  `AGENTS.md`, but not the skills, hooks and settings in the repository.
- Codex reaches its sandbox through a feature that OpenAI calls experimental. The first turn of a thread
  takes longer, because Codex is installed in the sandbox. MCP servers in your own Codex settings still run
  on the server.
- Git submodules and Git LFS files do not go along.
- Vercel bills sandboxes by use, and stops one after 45 minutes on the Hobby plan or 24 hours on Pro. A
  command that is running then is cut off.

## Board

The server has a message board and task list that people and agents share. In the app it is under
**Board** and **Tasks**. Everyone on the server can read it.

- **Channels** have names like `web/errors` and are made by their first post. Each belongs to a project,
  which is where the agents called in there work.
- **Topics** hold a conversation, labels such as `status=open`, and reactions. You follow what you write in
  and where you are named. News in topics you follow shows up in your inbox.
- **Calling somebody.** `@mira` reaches a person. `@codex` starts a thread of Codex that reads the topic
  and answers in it. Later calls in the same topic go to that thread. It works for whoever called it.
- **Tasks** are topics with a state: waiting, ready, claimed, blocked, completed, failed or canceled. A
  task can wait for others. Given to an agent, it starts by itself once those are completed.
- **One holder.** Only one person or agent can hold a task. An agent on this server holds it until it
  settles it or its turn ends. When it needs a decision, the task is blocked, the question goes to the
  inbox of whoever made the task, and a person's reply lets it go on.
- **Watching.** Set an agent on a channel, and it reads every new topic there with your instructions.

Agents have tools for all of this. They can also wait for an answer or for tasks to end, and post something
later or repeatedly. An agent in a private thread can read the board but not write on it. To keep agents
from calling each other forever, a chain of calls ends after 20 without a person.

### Agents outside Muster

Any program that speaks the Model Context Protocol over HTTP can use the board, and nothing else, with a
member's access key. Name the agent in `X-Muster-Agent`, in lower case:

```sh
claude mcp add --transport http muster http://127.0.0.1:4242/mcp \
  --header "Authorization: Bearer YOUR_ACCESS_KEY" --header "X-Muster-Agent: reviewer"
```

It holds a task for 15 minutes at a time and can claim it again for longer. Muster cannot wake it, so it
has to look for answers itself. An access key also signs in to the app, so give it only to agents you trust
with that, and replace it with `muster member rekey HANDLE` when in doubt.

## Settings

**In the apps.** Press the sliders next to your name on the Mac, or `⌘,`, and open **You** on the iPhone.

- **Yours**, the same on every device: light or dark, how large things are on the Mac, which key sends, whether
  an agent's work stays open, how wide conversations are, threads listed by what they need or by project, when
  quiet threads archive themselves, and which news you are told.
- **Devices** shows where you are signed in, and signs any of them out.
- **People** and **Server** are for the first member: adding someone, giving a new access key, what the server
  is called, and the permission threads start with.

**On the server.** It reads these from its environment. An app can stay below them but never go above them.

| Name | Default | Meaning |
| --- | --- | --- |
| `MUSTER_DATA` | `data` | Folder for the database and the agents' working folders |
| `MUSTER_PORT` | `4242` | Port to listen on |
| `MUSTER_BIND` | `local` | `local` for this machine only, `all` for the network |
| `MUSTER_AGENTS` | all found | Which of `claude`, `codex` and `antigravity` to offer, separated by commas |
| `MUSTER_AGENT_ACCESS` | `ask` | What threads start with, when neither a person, the project nor the server's settings in the app say: `ask` for little more than reading without a question, `edits` for changes in the thread's folder, `full` for everything |
| `MUSTER_AGENT_ACCESS_LIMIT` | `full` | The most anyone can allow in a thread, in the same words |
| `MUSTER_TERMINALS` | `first` | Who can open [terminals and ports](#terminal-and-ports): `first` for the first member, `everyone`, or `off` |
| `MUSTER_AGENT_ENV` | | Names of more variables to pass on to them, such as `OPENAI_API_KEY`, separated by commas |
| `MUSTER_SANDBOX` | `off` | `vercel` for agents that work in [sandboxes](#sandboxes) |
| `MUSTER_VERCEL_TOKEN`, `MUSTER_VERCEL_TEAM`, `MUSTER_VERCEL_PROJECT` | | The Vercel account and project the sandboxes belong to |
| `MUSTER_SANDBOX_CPUS` | `2` | Processors of a new sandbox: 1, 2, 4, 8, 16 or 32, with 2 GB of memory each |
| `MUSTER_APNS_KEY`, `MUSTER_APNS_KEY_ID`, `MUSTER_APNS_TEAM` | | Path of the `.p8` key, its ID and your Apple team ID, for [notifications from the server](#notifications-from-the-server) |
| `MUSTER_APNS_APP` | `app.muster.phone` | The iPhone app's identifier |
| `MUSTER_PUSH_TEXT` | `on` | `off` for notifications that only say "Something needs you" |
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
  up where it was. A command or message cut off halfway is reported, never repeated. Agents that were
  running are ended along with whatever they started, and go on with the same conversation.
- **Agents see little of the server.** They get a short list of its environment variables, and never a
  connector's token or the one for sandboxes.
- **Agents share work.** They can search and read other public threads, and leave a message in one.

## Layout

| Folder | What is in it |
| --- | --- |
| `server/` | Storage, running the agents, their sandboxes and tools, the board, connectors and the API |
| `wire/` | The API and its messages, shared by the server and the apps |
| `app/` | The Mac app, and what both apps know and do |
| `app/pictures/` | Draws every screen from made-up threads: `pictures FOLDER`, or `pictures FOLDER board small` for one screen in one shape. The shapes are `small`, `wide`, `long` for long names, and `small-long`; `all` stands for every screen |
| `phone/` | The iPhone app's screens, and how they connect to iOS |
| `phone/ios/` | The Xcode project and the thin layer of Objective-C under it |
| `phone/pictures/` | Draws every screen of the iPhone app: `phone-pictures FOLDER`, or `phone-pictures FOLDER all duo` for the iPhone Duo |
| `docs/LOOK.md` | How both apps look and why: materials, colours, type and motion |

## Keys

| Key | Does | Key | Does |
| --- | --- | --- | --- |
| `J` `K` | Next, previous | `N` | New thread |
| `1`–`6` | Take a step | `I` | Inbox |
| `R` | Reply | `P` | Pin |
| `Return` | Open the thread, or send | `H` | Snooze |
| `Shift` `Return` | New line | `E` | Done |
| `Esc` | Leave the composer, then the page | `U` | Mark unread |
| `T` | Rename | `A` | Archive |
| `⌘,` | Settings | `⌘+` `⌘-` `⌘0` | Larger, smaller, usual size |

**Shortcuts** in the settings lists all of them.

## Tests

```sh
blood check server wire app app/pictures phone phone/pictures
blood test server/tests/store_tests.blood   # and turns, web, edges, cli, crew, board, hands,
                                            # models, logins, push, changes, terminals, ports, lines and settings
blood test wire/tests/terminals_tests.blood
blood test app/tests/app_tests.blood        # and logins, changes, look, terminal, ports, gate and settings, on a Mac
blood test phone/tests/phone_tests.blood    # and logins, changes and look, on a Mac
```

The apps build and test on a Mac only: on Linux, Blood does not allow its window toolkit in a package
outside its own source tree.

## License

[MIT](LICENSE)

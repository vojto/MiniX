<p align="center"><img src="docs/images/icon.png" width="128" alt="MiniX icon"></p>

<h1 align="center">MiniX</h1>

<p align="center">A tiny X (Twitter) client for the Mac, written in SwiftUI.</p>

![MiniX: accounts on the left, threads in the middle, the open thread with a reply box on the right](docs/images/screenshot.jpg)

It does two things: write posts and read and reply to your mentions. It supports several accounts.

Layout works like Mail: accounts on the left, conversations in the middle, the open thread (or a new post) on the right.

Status: early, but in daily use. It signs in to real X accounts, posts and replies, keeps mentions and your own posts (with likes and views) in a local database, shows unread threads on the Dock icon, and notifies you about new mentions. Refresh is manual (⌘R): X charges per post read.

## Install on this Mac

```bash
bin/deploy
```

Builds the Release app, replaces `/Applications/MiniX.app` and opens it. Sign-ins and cached posts stay.

## Icon

Made from `design/icon-ideas/1-reply-bubble.png`. To switch to another picture:

```bash
uv run --with pillow python tools/make-icon.py design/icon-ideas/<file>.png MiniX/Assets.xcassets/AppIcon.appiconset
```

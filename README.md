# MiniX

A tiny X (Twitter) client for the Mac, written in SwiftUI.

It does two things: write posts and read and reply to your mentions. It supports several accounts.

Layout works like Mail: accounts on the left, conversations in the middle, the open thread (or a new post) on the right.

Status: early. The UI runs on sample data; X sign-in, posting and syncing come next.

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

# Coucal

See when your group chat is free, straight from everyone's Google Calendar,
and make plans in that free time. Coucal only sees when people are busy,
never what their events are.

Live at [coucal.app](https://coucal.app). Coucal runs as a website and as an
iMessage app on iPhone.

## What's in here

- `src/`: the website and the server the iPhone app talks to (Next.js,
  Prisma, Neon Postgres)
- `ios/`: the iPhone app and its iMessage extension (SwiftUI, built with
  XcodeGen from `ios/project.yml`)
- `prisma/`: the database schema and migrations
- `docs/`: the App Store listing text
- `design/`: the logo and app icon

## Getting started

New to the project? Start with [ONBOARDING.md](ONBOARDING.md) for setup, then
read [ROADMAP.md](ROADMAP.md) for the plan and the decisions behind it.

```bash
npm install
npm run dev
```

Then open [http://localhost:3000](http://localhost:3000).

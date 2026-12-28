# Rocket.Chat ARM64 Docker Images

Docker images for Rocket.Chat optimized for ARM64/AArch64 architecture.

## Available Images

| Version | Tag | Status |
|---------|-----|--------|
| 9.1.0 | `systemcrashpoa/nerdseverino:RC.9.1.0-arm64` | Latest |

## Quick Start

``yaml
services:
  rocketchat:
    image: systemcrashpoa/nerdseverino:RC.9.1.0-arm64
    restart: unless-stopped
    environment:
      - ROOT_URL=http://localhost:3000
      - MONGO_URL=mongodb://mongo:27017/rocketchat?replicaSet=rs0
      - MONGO_OPLOG_URL=mongodb://mongo:27017/local?replicaSet=rs0
    ports:
      - "3000:3000"
    depends_on:
      - mongo

  mongo:
    image: mongo:7
    restart: unless-stopped
    command: mongod --replSet rs0 --oplogSize 128
    volumes:
      - mongo_data:/data/db

volumes:
  mongo_data:
``

## Building

Images are automatically built via GitHub Actions when pushing to version branches (`9.*`).

## Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `ROOT_URL` | Your Rocket.Chat URL | `http://localhost:3000` |
| `MONGO_URL` | MongoDB connection string | Required |
| `MONGO_OPLOG_URL` | MongoDB oplog URL | Required |
| `PORT` | Application port | `3000` |

## Architecture

- **Base**: Node.js 24 on Debian Trixie Slim
- **Architecture**: ARM64/AArch64 only
- **Sharp**: Optimized for ARM64

# Backend recovery flow

### 1. Check if the backend is up

```bash
curl -s -o /dev/null -w "%{http_code}" http://localhost:4000/graphql
```

`200` → backend up, issue is elsewhere. stop and report.

### 2. Check Docker

```bash
docker info > /dev/null 2>&1 && echo "running" || echo "not running"
```

**Docker NOT running:**

```bash
open -a Docker
until docker info > /dev/null 2>&1; do sleep 2; done
echo "Docker ready"
```

**Docker running** → go to step 3.

### 3. Start environment

Run the project's environment start command (whatever boots the local backend), then wait for the API:

```bash
until curl -s -o /dev/null -w "%{http_code}" http://localhost:4000/graphql | grep -q "200"; do
  sleep 3
done
echo "backend ready"
```

Retry `yarn workspace ${ARGUMENTS:-web} graphql-types`.

---

## After pulling backend changes

Run in order:

```bash
yarn install
yarn workspace api run db:migrate
# then the project's environment start command
```

Then retry `yarn workspace ${ARGUMENTS:-web} graphql-types`.

> Adjust the URLs, workspace names, and start command to your project. The flow
> (check up → check Docker → boot → wait → retry) is the reusable part.

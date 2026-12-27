# PropaKeep Vendor Network

This is the independently built and deployable Vendor Network frontend. It is not part of the PropaKeep Property Management SPA. It uses the shared Rails API through versioned marketplace endpoints and vendor-scoped bearer tokens.

## Local development

Start the Rails API from the repository root on port 3000, then in a second terminal:

```sh
cd vendor-frontend
npm install
npm run dev
```

Open http://localhost:5174. Vite proxies `/api` requests to the local Rails API, avoiding local CORS configuration.

## Production deployment

Create a separate Vercel project with the repository root directory set to `vendor-frontend`. The included `vercel.json` handles client-side routes. Configure `VITE_API_URL` to the Rails API origin. The Rails API must allow the deployed vendor frontend origin through `VENDOR_FRONTEND_URL`.

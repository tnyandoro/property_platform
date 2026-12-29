# Vendor verification document security

Verification documents are stored as Cloudinary `authenticated` assets. They must never use the ordinary Active Storage Cloudinary service, because that service is configured for the application's existing media and does not guarantee authenticated delivery.

## Required runtime configuration

The application requires:

- `CLOUDINARY_URL` configured with the application's Cloudinary credentials.
- `CLAMAV_HOST` set to a private, reachable ClamAV daemon hostname.
- `CLAMAV_PORT` set to the ClamAV daemon TCP port (defaults to `3310`).

Keep the ClamAV daemon on a private network. Do not expose its TCP port to the public internet. The application sends file bytes using ClamAV's `INSTREAM` protocol.

## Upload and review rules

- Only PDF, JPEG, and PNG files are accepted. The server checks file signatures rather than trusting the browser-supplied MIME type or filename.
- Maximum document size is 15 MB.
- Cloudinary uploads explicitly use the `authenticated` delivery type and an unpredictable application-generated public ID.
- The database stores the immutable Cloudinary asset ID and the authenticated asset metadata. Public or signed Cloudinary URLs are never returned to clients.
- Downloads require vendor owner/manager workspace authorization or platform-administrator authorization. The server generates a short-lived Cloudinary private-download URL and retrieves it over HTTPS with certificate verification enabled; redirects are not followed.
- Every upload begins with `scan_status=pending`. A background job retrieves the private asset and sends it to ClamAV. Only a successful clean scan changes the status to `clean`; malware detection changes it to `rejected`.
- Submission is blocked until at least one document exists and every document has a `clean` scan status. Platform review repeats this check.
- If ClamAV is unavailable or not configured, scan jobs retry and documents remain pending. The application fails closed: vendors cannot submit unscanned documents.

## Deployment gate

Before enabling vendor verification in a production environment, provision and test a private ClamAV service, configure `CLAMAV_HOST` and `CLAMAV_PORT`, and verify that a harmless PDF/image is marked clean while an antivirus test file is rejected. Do not mark documents clean manually or bypass the scan gate.

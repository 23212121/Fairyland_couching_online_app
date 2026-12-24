# S3 / MinIO CORS for Flutter Web multipart uploads

Flutter web uploads video chunks with **HTTP PUT** directly to presigned URLs. Configure CORS on the bucket so browsers can read the **ETag** response header.

## MinIO (local dev)

```bash
mc alias set local http://localhost:9000 fairyland fairyland-secret
mc cors set local/fairyland infra/minio/cors.json
```

## `cors.json` example

```json
[
  {
    "AllowedOrigins": [
      "http://localhost:7358",
      "http://127.0.0.1:7358",
      "http://localhost:7360",
      "http://127.0.0.1:7360"
    ],
    "AllowedMethods": ["PUT", "GET", "HEAD"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["ETag"],
    "MaxAgeSeconds": 3600
  }
]
```

## AWS S3

Apply the same CORS rules on the production bucket. Keep Block Public Access enabled; only presigned PUT/GET is used.

## Lifecycle

Abort incomplete multipart uploads after **7 days** (S3 lifecycle rule `AbortIncompleteMultipartUpload`).
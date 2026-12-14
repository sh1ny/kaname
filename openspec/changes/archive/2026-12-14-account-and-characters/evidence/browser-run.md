# Direct picture check

A release Flutter web build on a local install origin used three [public EVE examples](https://developers.eveonline.com/docs/services/image-server/). Chrome for Testing 159 loaded `main.dart.wasm` and `skwasm.wasm` by default. Forcing CanvasKit loaded `main.dart.js` and `canvaskit.wasm` from the same build.

Both renderers decoded and drew a 128 × 128 portrait (7,330 bytes), a 64 × 64 corporation logo (6,522 bytes) and a 64 × 64 alliance logo (9,904 bytes). Blocking all three requests left initials and tickers in the same spaces on both renderers.

Each live run made three cross-origin requests, all to `images.evetech.net`. The browser sent the install origin. No request sent an authorization header, cookie or the install's test session marker. Requests used a separate HTTP client with redirects disabled. The host can see the pilot’s IP address and the requested subject IDs.

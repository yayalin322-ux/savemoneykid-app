# Android product images (0.4.6+)

Automatic product image downloads have one destination: `https://savemoneykid.yayalin.com/api/public/product-image?url=...`. Android validates the catalog image URL as an allowed source before placing it in the `url` query parameter with one layer of form encoding. It never connects to that source URL, never follows redirects from the proxy, and retains a built-in category image on failure. The disk cache is versioned separately from earlier direct-image builds. Purchase links still open in the external browser only when selected.

The server must permit only the two catalog image host/path families, deny redirect egress unless a same-policy hop is explicitly authorized, use its own upstream request identity, and keep users' IP, agent, cookies, credentials and member information out of the upstream fetch. This change is scoped to Android 0.4.6 and newer; earlier builds and iOS are unchanged.

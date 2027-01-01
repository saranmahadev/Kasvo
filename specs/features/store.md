# Store and site

What Google Play needs besides the app: a privacy policy linked from the app and the listing, a site to hold it, and images and texts in the accepted sizes. How to publish: `docs/store/README.md`.

Kasvo has no network permission, so the phone's browser opens the policy. Without a browser the app shows the address.

- [x] STORE-1 Android copies nothing to the cloud or to a new phone, where the key would not be there to open it
- [x] STORE-2 Profile opens the privacy policy, which covers every permission; the app, the site and the listing give one address
- [x] STORE-3 The site is plain files at kasvo.saranmahadev.in and loads nothing from other servers
- [x] STORE-4 The store images and texts fit Google Play's limits
- [x] STORE-5 Profile lists the licences of everything bundled, the typeface included
- [?] STORE-6 The policy opens in the browser on a real phone
- [x] STORE-7 The app ID is in.saranmahadev.kasvo, and everything that names the app uses it

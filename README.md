# Monopoly Banking — your real app

Two versions are in here:

1. **`github-pages/`** — the web app version. Put it on GitHub Pages, open the link in Safari on your iPhone, tap Share → **Add to Home Screen**, and it sits on your home screen and opens full-screen like a real app. No Mac needed. This is the same trick your mom used.
2. **`MonopolyBanking.zip`** — the real native iPhone app code (SwiftUI). This one needs a Mac with Xcode to put on your phone.

---

## Option 1: GitHub Pages (easiest, no Mac)

1. Go to [github.com](https://github.com) and sign in (make a free account if you don't have one).
2. Tap the **+** at the top right → **New repository**. Name it `monopoly-banking`, leave it **Public**, and tap **Create repository**.
3. On the new repo page, tap **uploading an existing file** and upload everything inside the `github-pages` folder: `index.html`, `manifest.webmanifest`, `sw.js`, `icon-192.png`, `icon-512.png`, and `apple-touch-icon.png`. Then tap **Commit changes**.
4. Tap **Settings** (top of the repo) → **Pages** (left side). Under "Build and deployment", set Source to **Deploy from a branch**, Branch to **main** and folder to **/ (root)**, then tap **Save**.
5. Wait a minute or two, refresh the Pages settings page, and it will show your link — it looks like `https://YOUR-USERNAME.github.io/monopoly-banking/`.
6. Open that link in **Safari** on your iPhone (it has to be Safari for this step).
7. Tap the **Share** button (the square with the arrow) → **Add to Home Screen** → **Add**.
8. Done — the Monopoly Banking icon is on your home screen and opens full-screen. It even works offline after the first open.

Your game (players, money, whose turn) is saved on your phone, so closing the app doesn't lose it.

## Option 2: Native app with Xcode (needs a Mac)

You need a Mac. Xcode is free from the Mac App Store.

1. Install **Xcode** from the Mac App Store on the Mac (it's a big download, give it time).
2. Download `MonopolyBanking.zip`, double-click it to unzip, and open the `MonopolyBanking` folder.
3. Double-click **`MonopolyBanking.xcodeproj`** — it opens in Xcode.
4. In Xcode, click the blue **MonopolyBanking** project icon at the top of the left sidebar, then the **Signing & Capabilities** tab.
5. Check **Automatically manage signing**, and under **Team**, pick your Apple ID. If it's not listed, choose **Add an Account…**, sign in with your Apple ID, then pick your name where it says **(Personal Team)**.
6. Plug your iPhone into the Mac with a cable. If your phone asks, tap **Trust** and enter your passcode.
7. At the top of Xcode, click the device menu (next to the ▶ button) and pick your iPhone.
8. If Xcode or your phone mentions **Developer Mode**: on your iPhone go to **Settings → Privacy & Security → Developer Mode**, turn it on, and restart the phone when it asks. Then plug it back in.
9. Press the **▶ Run** button in Xcode. The first build takes a bit. The app installs on your phone and opens.
10. If the phone says the developer isn't trusted: **Settings → General → VPN & Device Management**, tap your Apple ID, and tap **Trust**.

**Heads up on the free way:** with a free Apple ID, the app stops opening after **7 days**. That's Apple's rule for free signing. To fix it, plug the phone back into the Mac and press ▶ Run in Xcode again — that refreshes it for another 7 days. Your saved game stays.

A paid Apple Developer account (**$99/year**) removes the 7-day limit and is required for TestFlight and the App Store. If you ever wanted it on the App Store, the name would have to change first — "Monopoly" is Hasbro's trademark.

> Note: this code was written and checked on a Linux computer, which can't compile iPhone apps. The first real build happens when you press ▶ Run in Xcode on the Mac. If Xcode shows a red error, send a screenshot of it and it can be fixed.

---

## How to use the app

- Add 2 to 6 players, pick each person's color and token, and link each card once — scan it with the camera or type its code. You never have to scan again.
- Set the starting money (it's $1,500 unless you change it) and tap **START GAME**. Player 1 is up right away — there's no Start button on turns.
- On your turn: **Buy**, **Pay Player**, **Collect**, **Pay Bank**, or one tap for **Pass GO +$200**. The app already knows it's you, so buying never asks for your card.
- Tap **END TURN** and the next player is up instantly. Everybody's money is always on screen.
- Made a mistake? **Undo** takes back the last transaction, **History** shows everything, and **New Game** starts over with the same players.

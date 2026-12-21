// This intentionally hijacks EVERY download the browser starts: Zen's own
// download is cancelled and erased on sight, and the real URL/cookies/UA are
// forwarded to the obelisk-idm daemon (via the native host) to fetch instead.
// MV2, not MV3: Firefox-family nativeMessaging is only reliable under MV2 at
// the moment (MV3 background scripts can be killed before sendNativeMessage
// resolves), and Zen is a Firefox fork so it inherits that limitation.

const handledIds = new Set();

browser.downloads.onCreated.addListener(async (item) => {
  if (handledIds.has(item.id)) return;
  handledIds.add(item.id);

  // Only http(s) can actually be re-fetched by the daemon. blob:/data: URLs
  // are page-generated content that only exists in the tab's memory (export
  // buttons, canvas/JS-built files) — cancelling those would just destroy
  // the user's download with nothing to replace it, since there's no URL
  // our daemon could fetch instead. file:/about: aren't real downloads to
  // redirect either. Let Zen handle all of these itself.
  const targetUrlForScheme = item.finalUrl || item.url;
  const scheme = (targetUrlForScheme.split(":")[0] || "").toLowerCase();
  if (scheme !== "http" && scheme !== "https") {
    console.log("[obelisk-idm] leaving non-http(s) download to Zen", scheme, item.id);
    return;
  }

  try {
    await browser.downloads.cancel(item.id);
  } catch (e) {
    console.error("[obelisk-idm] cancel failed", item.id, e);
  }
  try {
    await browser.downloads.erase({ id: item.id });
  } catch (e) {
    console.error("[obelisk-idm] erase failed", item.id, e);
  }

  const targetUrl = item.finalUrl || item.url;

  let cookieHeader;
  try {
    const cookies = await browser.cookies.getAll({ url: targetUrl });
    if (cookies.length) {
      cookieHeader = cookies.map((c) => `${c.name}=${c.value}`).join("; ");
    }
  } catch (e) {
    console.error("[obelisk-idm] cookies.getAll failed", e);
  }

  const message = { op: "add", url: targetUrl, user_agent: navigator.userAgent };
  if (item.filename) message.filename = item.filename.split("/").pop();
  if (item.referrer) message.referrer = item.referrer;
  if (cookieHeader) message.cookie = cookieHeader;

  try {
    const response = await browser.runtime.sendNativeMessage("org.obelisk.idm", message);
    console.log("[obelisk-idm] response", response);
  } catch (e) {
    console.error("[obelisk-idm] sendNativeMessage failed", e);
  }
});

// A link to another site that asks for a new tab opens in the desktop's browser. A window
// of its own, such as one to log in, stays with the page that opened it.
chrome.webNavigation.onCreatedNavigationTarget.addListener(async ({ sourceTabId, tabId, url }) => {
    const source = await chrome.tabs.get(sourceTabId);
    if (!/^https?:/.test(url) || new URL(url).host === new URL(source.url).host)
        return;
    const { windowId } = await chrome.tabs.get(tabId);
    const { type } = await chrome.windows.get(windowId);
    if (type !== "normal")
        return;
    await chrome.runtime.sendNativeMessage("minishell.links", { url });
    chrome.tabs.remove(tabId);
});

// A link that leaves the app opens in the desktop's browser.
chrome.webNavigation.onCreatedNavigationTarget.addListener(async ({ sourceTabId, tabId, url }) => {
    const source = await chrome.tabs.get(sourceTabId);
    if (!/^https?:/.test(url) || new URL(url).host === new URL(source.url).host)
        return;
    await chrome.runtime.sendNativeMessage("minishell.links", { url });
    chrome.tabs.remove(tabId);
});

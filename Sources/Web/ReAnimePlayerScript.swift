import Foundation

/// JavaScript payload injected into Re:ANIME and its flixcloud.cc ArtPlayer iframe.
/// Ports key UX improvements from Re:anime X:
/// - Inline & Picture-in-Picture video attribute enforcement
/// - Double-tap seek (±10s) and hold-to-2x speed gestures on ArtPlayer
/// - Watchlist pagination `replaceState` -> `pushState` fix for back navigation
/// - Auto-detection of logged-in user via `/api/v1/user/ws-ticket`
/// - Watch state reporting to native Swift (for Discord Rich Presence)
enum ReAnimePlayerScript {
    static func build(gesturesEnabled: Bool) -> String {
        let gesturesFlag = gesturesEnabled ? "true" : "false"
        return """
        (function() {
            if (window.__REANIME_IOS_INIT__) return;
            window.__REANIME_IOS_INIT__ = true;

            const GESTURES_ENABLED = \(gesturesFlag);
            const postNative = (type, payload) => {
                try {
                    if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.reanimeBridge) {
                        window.webkit.messageHandlers.reanimeBridge.postMessage({ type, payload });
                    }
                } catch (_) {}
            };

            // 1. Block JS popups/click-hijacks + mobile ergonomics + hide duplicate site bottom nav
            try { window.open = function() { return null; }; } catch (_) {}
            document.documentElement.style.webkitTouchCallout = 'none';

            if (window === window.top) {
                const style = document.createElement('style');
                style.textContent = `
                    /* Hide Re:ANIME's duplicate mobile bottom nav bar so only our native dock shows */
                    nav.fixed.bottom-0,
                    div.fixed.bottom-0.inset-x-0,
                    footer + nav,
                    [class*="bottom-nav"],
                    [class*="mobile-nav"] {
                        display: none !important;
                    }
                    body {
                        padding-bottom: 88px !important;
                    }
                `;
                document.head.appendChild(style);

                // Fallback DOM sweep for any fixed bottom bar with HOME/SEARCH/SCHEDULE links
                const hideSiteBottomBar = () => {
                    document.querySelectorAll('nav, div').forEach(el => {
                        if (el.id === '__reanime_ios_hud') return;
                        const cs = getComputedStyle(el);
                        if (cs.position === 'fixed' && parseFloat(cs.bottom) <= 4 && el.offsetHeight > 40 && el.offsetHeight < 95) {
                            const txt = (el.innerText || '').toUpperCase();
                            if (txt.includes('HOME') && txt.includes('SEARCH') && txt.includes('SCHEDULE')) {
                                el.style.setProperty('display', 'none', 'important');
                            }
                        }
                    });
                };
                hideSiteBottomBar();
                setInterval(hideSiteBottomBar, 1500);
            }

            const patchVideos = () => {
                document.querySelectorAll('video').forEach(v => {
                    v.setAttribute('playsinline', '');
                    v.setAttribute('webkit-playsinline', '');
                    v.removeAttribute('disablepictureinpicture');
                });
            };
            patchVideos();
            new MutationObserver(patchVideos).observe(document.documentElement, { childList: true, subtree: true });

            // 2. Watchlist pagination back-nav fix (main frame only)
            if (window === window.top) {
                const origReplace = history.replaceState.bind(history);
                history.replaceState = function(state, title, url) {
                    if (typeof url === 'string' && location.pathname.startsWith('/watchlist') && url.includes('page=')) {
                        return history.pushState(state, title, url);
                    }
                    return origReplace(state, title, url);
                };

                // 3. Auto-detect logged-in account identity via /api/v1/user/ws-ticket
                const detectAccount = async () => {
                    try {
                        const res = await fetch('/api/v1/user/ws-ticket', { credentials: 'include' });
                        if (!res.ok) return;
                        const data = await res.json();
                        const ticket = data && (data.ticket || data.token || '');
                        if (typeof ticket === 'string' && ticket.length > 0) {
                            const decoded = atob(ticket.split('.')[0] || ticket);
                            const parts = decoded.split('|');
                            if (parts[0]) {
                                postNative('accountDetected', {
                                    username: parts[0],
                                    avatarURL: parts[2] || ''
                                });
                            }
                        }
                    } catch (_) {}
                };
                setTimeout(detectAccount, 1500);

                // 4. Report current /watch/<slug> page to native layer for Discord RPC
                let lastWatchKey = '';
                const reportWatchState = () => {
                    const m = location.pathname.match(/^\\/watch\\/([^/?#]+)/);
                    if (!m) {
                        if (lastWatchKey !== 'browsing') {
                            lastWatchKey = 'browsing';
                            postNative('watchState', { watching: false, title: '', episode: '' });
                        }
                        return;
                    }
                    const params = new URLSearchParams(location.search);
                    const ep = params.get('ep') || '1';
                    const rawTitle = (document.title || m[1]).replace(/\\s*[-|].*Re:?ANIME.*$/i, '').trim();
                    const key = m[1] + ':' + ep + ':' + rawTitle;
                    if (key !== lastWatchKey) {
                        lastWatchKey = key;
                        postNative('watchState', {
                            watching: true,
                            slug: m[1],
                            title: rawTitle || m[1],
                            episode: ep
                        });
                    }
                };
                setInterval(reportWatchState, 4000);
                setTimeout(reportWatchState, 1200);
            }

            // 5. Player gestures: double-tap seek (±10s) & long-press 2x speed
            if (GESTURES_ENABLED) {
                let lastTapTime = 0;
                let lastTapX = 0;
                let holdTimer = null;
                let holding2x = false;
                let prevRate = 1.0;

                const getActiveVideo = () => {
                    const vids = Array.from(document.querySelectorAll('video'));
                    return vids.find(v => !v.paused && v.readyState > 1) || vids[0] || null;
                };

                const showHud = (text) => {
                    let hud = document.getElementById('__reanime_ios_hud');
                    if (!hud) {
                        hud = document.createElement('div');
                        hud.id = '__reanime_ios_hud';
                        Object.assign(hud.style, {
                            position: 'fixed', top: '14%', left: '50%', transform: 'translateX(-50%)',
                            padding: '6px 14px', borderRadius: '999px', background: 'rgba(8,9,13,0.82)',
                            color: '#84cc16', fontFamily: '-apple-system, sans-serif', fontSize: '14px',
                            fontWeight: '700', zIndex: '2147483647', pointerEvents: 'none',
                            border: '1px solid rgba(132,204,22,0.45)', transition: 'opacity 0.2s'
                        });
                        document.body.appendChild(hud);
                    }
                    hud.textContent = text;
                    hud.style.opacity = '1';
                    clearTimeout(hud.__t);
                    hud.__t = setTimeout(() => { hud.style.opacity = '0'; }, 750);
                };

                document.addEventListener('touchstart', (e) => {
                    const video = getActiveVideo();
                    if (!video || e.touches.length !== 1) return;
                    const rect = video.getBoundingClientRect();
                    const t = e.touches[0];
                    if (t.clientX < rect.left || t.clientX > rect.right || t.clientY < rect.top || t.clientY > rect.bottom) return;

                    // Long-press for 2x speed
                    clearTimeout(holdTimer);
                    holdTimer = setTimeout(() => {
                        if (!video.paused) {
                            prevRate = video.playbackRate || 1.0;
                            video.playbackRate = 2.0;
                            holding2x = true;
                            showHud('2.0x Speed');
                        }
                    }, 420);

                    // Double-tap left/right for ±10s seek
                    const now = Date.now();
                    if (now - lastTapTime < 280 && Math.abs(t.clientX - lastTapX) < 60) {
                        clearTimeout(holdTimer);
                        const relX = (t.clientX - rect.left) / Math.max(rect.width, 1);
                        if (relX < 0.35) {
                            video.currentTime = Math.max(0, video.currentTime - 10);
                            showHud('-10s');
                        } else if (relX > 0.65) {
                            video.currentTime = Math.min(video.duration || video.currentTime + 10, video.currentTime + 10);
                            showHud('+10s');
                        }
                        lastTapTime = 0;
                    } else {
                        lastTapTime = now;
                        lastTapX = t.clientX;
                    }
                }, { passive: true });

                const endHold = () => {
                    clearTimeout(holdTimer);
                    if (holding2x) {
                        const video = getActiveVideo();
                        if (video) video.playbackRate = prevRate;
                        holding2x = false;
                        showHud(prevRate.toFixed(1) + 'x');
                    }
                };
                document.addEventListener('touchend', endHold, { passive: true });
                document.addEventListener('touchcancel', endHold, { passive: true });
            }
        })();
        """
    }
}

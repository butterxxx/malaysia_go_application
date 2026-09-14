/* =========================================================
   MY GO DIGITAL TRAVEL PASSPORT
   Web Passport Controller
========================================================= */


/* =========================================================
   SUPABASE CONFIGURATION
========================================================= */

const SUPABASE_DATA_URL =
    "https://dqzjtmlnpzlamctqwdew.supabase.co/functions/v1/get-passport-data";


/* =========================================================
   MALAYSIA STATES / TERRITORIES
========================================================= */

const MALAYSIA_STATES = [
    { name: "Johor", code: "JHR" },
    { name: "Kedah", code: "KDH" },
    { name: "Kelantan", code: "KTN" },
    { name: "Melaka", code: "MLK" },
    { name: "Negeri Sembilan", code: "NSN" },
    { name: "Pahang", code: "PHG" },
    { name: "Penang", code: "PNG" },
    { name: "Perak", code: "PRK" },
    { name: "Perlis", code: "PLS" },
    { name: "Sabah", code: "SBH" },
    { name: "Sarawak", code: "SWK" },
    { name: "Selangor", code: "SGR" },
    { name: "Terengganu", code: "TRG" },
    { name: "Kuala Lumpur", code: "KUL" },
    { name: "Putrajaya", code: "PJY" },
    { name: "Labuan", code: "LBN" }
];


/* =========================================================
   PAGE CONFIGURATION
========================================================= */

const PAGE_NAMES = [
    "cover",
    "identity",
    "stamps",
    "postcards",
    "achievement"
];


let currentPage = 0;
let passportData = null;
let touchStartX = 0;
let touchEndX = 0;


/* =========================================================
   DOM ELEMENTS
========================================================= */

let loadingScreen = null;
let errorScreen = null;
let passportApp = null;
let errorMessage = null;
let retryBtn = null;
let refreshBtn = null;
let shareBtn = null;
let previousBtn = null;
let nextBtn = null;
let pageCounter = null;
let pageDots = [];
let passportPages = [];
let passportBook = null;


/* =========================================================
   INITIALIZE DOM
========================================================= */

function initializeDom() {

    loadingScreen =
        document.getElementById("loadingScreen");

    errorScreen =
        document.getElementById("errorScreen");

    passportApp =
        document.getElementById("passportApp");

    errorMessage =
        document.getElementById("errorMessage");

    retryBtn =
        document.getElementById("retryBtn");

    refreshBtn =
        document.getElementById("refreshBtn");

    shareBtn =
        document.getElementById("shareBtn");

    previousBtn =
        document.getElementById("previousBtn");

    nextBtn =
        document.getElementById("nextBtn");

    pageCounter =
        document.getElementById("pageCounter");

    pageDots =
        Array.from(
            document.querySelectorAll(".page-dot")
        );

    passportPages =
        Array.from(
            document.querySelectorAll(".passport-page")
        );

    passportBook =
        document.getElementById("passportBook");


    console.log(
        "Passport DOM initialized.",
        {
            loadingScreen: !!loadingScreen,
            errorScreen: !!errorScreen,
            passportApp: !!passportApp,
            errorMessage: !!errorMessage,
            retryBtn: !!retryBtn,
            refreshBtn: !!refreshBtn,
            shareBtn: !!shareBtn,
            previousBtn: !!previousBtn,
            nextBtn: !!nextBtn,
            pageCounter: !!pageCounter,
            pageDots: pageDots.length,
            passportPages: passportPages.length,
            passportBook: !!passportBook
        }
    );


    if (!loadingScreen) {
        console.error(
            "Missing HTML element: #loadingScreen"
        );
    }


    if (!errorScreen) {
        console.error(
            "Missing HTML element: #errorScreen"
        );
    }


    if (!passportApp) {
        console.error(
            "Missing HTML element: #passportApp"
        );
    }


    if (passportPages.length !== 5) {
        console.warn(
            "Expected 5 passport pages but found:",
            passportPages.length
        );
    }

}


/* =========================================================
   GET SHARE TOKEN
========================================================= */

function getShareToken() {

    const urlParams =
        new URLSearchParams(
            window.location.search
        );


    const queryToken =
        urlParams.get("token");


    if (queryToken) {
        return queryToken.trim();
    }


    const pathParts =
        window.location.pathname
            .split("/")
            .filter(
                function (part) {
                    return part.length > 0;
                }
            );


    const passportIndex =
        pathParts.indexOf("passport");


    if (
        passportIndex !== -1 &&
        pathParts[passportIndex + 1]
    ) {

        return pathParts[
            passportIndex + 1
        ].trim();

    }


    return null;

}


/* =========================================================
   UI STATE HELPERS
========================================================= */

/*
 * These functions intentionally control BOTH:
 *
 * 1. The "hidden" CSS class
 * 2. The inline display property
 *
 * This prevents the loading/error screens from remaining
 * visible if another CSS rule overrides .hidden.
 */


/* =========================================================
   SHOW LOADING
========================================================= */

function showLoading() {

    console.log(
        "UI state: LOADING"
    );


    if (loadingScreen) {

        loadingScreen.classList.remove(
            "hidden"
        );

        loadingScreen.style.display =
            "";

    }


    if (errorScreen) {

        errorScreen.classList.add(
            "hidden"
        );

        errorScreen.style.display =
            "none";

    }


    if (passportApp) {

        passportApp.classList.add(
            "hidden"
        );

        passportApp.style.display =
            "none";

    }

}


/* =========================================================
   SHOW PASSPORT
========================================================= */

function showPassport() {

    console.log(
        "UI state: PASSPORT"
    );


    /*
     * Hide loading screen completely.
     */

    if (loadingScreen) {

        loadingScreen.classList.add(
            "hidden"
        );

        loadingScreen.style.display =
            "none";

    }


    /*
     * Hide error screen completely.
     */

    if (errorScreen) {

        errorScreen.classList.add(
            "hidden"
        );

        errorScreen.style.display =
            "none";

    }


    /*
     * Show passport.
     */

    if (passportApp) {

        passportApp.classList.remove(
            "hidden"
        );

        passportApp.style.display =
            "";

    }

}


/* =========================================================
   SHOW ERROR
========================================================= */

function showError(
    message
) {

    console.log(
        "UI state: ERROR",
        message
    );


    /*
     * Hide loading screen.
     */

    if (loadingScreen) {

        loadingScreen.classList.add(
            "hidden"
        );

        loadingScreen.style.display =
            "none";

    }


    /*
     * Hide passport.
     */

    if (passportApp) {

        passportApp.classList.add(
            "hidden"
        );

        passportApp.style.display =
            "none";

    }


    /*
     * Show error screen.
     */

    if (errorScreen) {

        errorScreen.classList.remove(
            "hidden"
        );

        errorScreen.style.display =
            "";

    }


    if (errorMessage) {

        errorMessage.textContent =
            message ||
            "Something went wrong while loading your passport.";

    }

}


/* =========================================================
   LOAD PASSPORT
========================================================= */

async function loadPassport() {

    console.log(
        "Starting passport loading..."
    );


    showLoading();


    const shareToken =
        getShareToken();


    console.log(
        "Detected passport token:",
        shareToken
    );


    if (!shareToken) {

        showError(
            "No passport share token was found in this link."
        );

        return;

    }


    try {

        const apiUrl =
            SUPABASE_DATA_URL +
            "/" +
            encodeURIComponent(
                shareToken
            );


        console.log(
            "Loading passport data from:",
            apiUrl
        );


        const response =
            await fetch(
                apiUrl,
                {
                    method: "GET",

                    cache: "no-store",

                    headers: {
                        "Accept":
                            "application/json"
                    }
                }
            );


        console.log(
            "Passport API status:",
            response.status
        );


        if (!response.ok) {

            let message =
                "Server returned HTTP " +
                response.status +
                ".";


            try {

                const errorData =
                    await response.json();


                console.error(
                    "Passport API error:",
                    errorData
                );


                if (
                    errorData &&
                    errorData.error
                ) {

                    message =
                        String(
                            errorData.error
                        );

                }

            } catch (jsonError) {

                console.warn(
                    "Unable to parse API error JSON:",
                    jsonError
                );

            }


            throw new Error(
                message
            );

        }


        const data =
            await response.json();


        console.log(
            "Passport data received:",
            data
        );


        if (
            !data ||
            typeof data !== "object"
        ) {

            throw new Error(
                "The passport API returned invalid data."
            );

        }


        passportData =
            data;


        console.log(
            "Starting passport rendering..."
        );


        renderPassport(
            data
        );


        console.log(
            "Passport rendering completed successfully."
        );


        /*
         * IMPORTANT:
         * Only show the passport AFTER all rendering
         * has completed successfully.
         */

        showPassport();


        console.log(
            "Passport displayed successfully."
        );

    } catch (error) {

        console.error(
            "PASSPORT LOADING ERROR:",
            error
        );


        showError(
            error &&
            error.message
                ? error.message
                : "Unable to load the digital passport."
        );

    }

}


/* =========================================================
   RENDER PASSPORT
========================================================= */

function renderPassport(
    data
) {

    if (
        !data ||
        typeof data !== "object"
    ) {

        throw new Error(
            "Invalid passport data."
        );

    }


    renderCover(
        data
    );


    renderIdentity(
        data
    );


    renderStamps(
        data
    );


    renderPostcards(
        data
    );


    renderAchievements(
        data
    );


    goToPage(
        0
    );

}


/* =========================================================
   COVER PAGE
========================================================= */

function renderCover(
    data
) {

    const name =
        data.userName ||
        "TRAVELLER";


    const level =
        Number(
            data.level
        ) || 1;


    const xp =
        Number(
            data.xp
        ) || 0;


    const states =
        Number(
            data.visitedStates
        ) || 0;


    setText(
        "coverUserName",
        String(
            name
        ).toUpperCase()
    );


    setText(
        "coverLevel",
        level
    );


    setText(
        "coverXp",
        formatNumber(
            xp
        )
    );


    setText(
        "coverStates",
        states
    );

}


/* =========================================================
   IDENTITY PAGE
========================================================= */

function renderIdentity(
    data
) {

    const name =
        data.userName ||
        "Traveller";


    const role =
        data.role ||
        "User";


    const level =
        Number(
            data.level
        ) || 1;


    const currentLevelXp =
        Number(
            data.currentLevelXp
        ) || 0;


    let levelProgress =
        Number(
            data.levelProgress
        ) || 0;


    const attractions =
        Number(
            data.visitedAttractions
        ) || 0;


    const trails =
        Number(
            data.visitedTrails
        ) || 0;


    const states =
        Number(
            data.visitedStates
        ) || 0;


    const badges =
        Number(
            data.unlockedBadges
        ) || 0;


    if (
        levelProgress > 1
    ) {

        levelProgress =
            levelProgress / 100;

    }


    levelProgress =
        Math.max(
            0,
            Math.min(
                levelProgress,
                1
            )
        );


    setText(
        "identityName",
        name
    );


    setText(
        "identityRole",
        formatRole(
            role
        )
    );


    setText(
        "identityLevel",
        "LEVEL " + level
    );


    setText(
        "levelNumber",
        "LEVEL " + level
    );


    setText(
        "levelXpText",
        formatNumber(
            currentLevelXp
        ) +
        " / 200 XP"
    );


    const progressElement =
        document.getElementById(
            "levelProgress"
        );


    if (progressElement) {

        progressElement.style.width =
            (levelProgress * 100) +
            "%";

    }


    setText(
        "identityAttractions",
        attractions
    );


    setText(
        "identityTrails",
        trails
    );


    setText(
        "identityStates",
        states
    );


    setText(
        "identityBadges",
        badges
    );


    renderProfileImage(
        data.avatarUrl
    );


    setText(
        "mrzName",
        createMrzName(
            name
        )
    );


    setText(
        "mrzLevel",
        String(
            level
        ).padStart(
            4,
            "0"
        )
    );

}


/* =========================================================
   PROFILE IMAGE
========================================================= */

function renderProfileImage(
    avatarUrl
) {

    const image =
        document.getElementById(
            "profileImage"
        );


    const defaultIcon =
        document.getElementById(
            "defaultProfileIcon"
        );


    if (
        !image ||
        !defaultIcon
    ) {

        console.warn(
            "Profile image elements not found."
        );

        return;

    }


    if (
        !avatarUrl ||
        typeof avatarUrl !== "string"
    ) {

        image.removeAttribute(
            "src"
        );

        image.style.display =
            "none";

        defaultIcon.style.display =
            "flex";

        return;

    }


    image.src =
        avatarUrl;


    image.style.display =
        "block";


    defaultIcon.style.display =
        "none";


    image.onerror =
        function () {

            console.warn(
                "Unable to load avatar image:",
                avatarUrl
            );


            image.style.display =
                "none";


            defaultIcon.style.display =
                "flex";

        };

}


/* =========================================================
   STAMPS
========================================================= */

function renderStamps(
    data
) {

    const container =
        document.getElementById(
            "stampsGrid"
        );


    if (!container) {

        console.warn(
            "stampsGrid element not found."
        );

        return;

    }


    container.innerHTML =
        "";


    const visitedNames =
        Array.isArray(
            data.visitedStateNames
        )
            ? data.visitedStateNames
            : [];


    const normalizedVisited =
        visitedNames.map(
            function (state) {

                return normalizeStateName(
                    state
                );

            }
        );


    const visitedCount =
        Number(
            data.visitedStates
        ) ||
        normalizedVisited.length;


    setText(
        "stampCount",
        Math.min(
            visitedCount,
            16
        ) +
        " OF 16"
    );


    MALAYSIA_STATES.forEach(
        function (state) {

            const normalizedStateName =
                normalizeStateName(
                    state.name
                );


            const unlocked =
                normalizedVisited.includes(
                    normalizedStateName
                );


            const stamp =
                document.createElement(
                    "div"
                );


            stamp.className =
                unlocked
                    ? "state-stamp unlocked"
                    : "state-stamp locked";


            const circle =
                document.createElement(
                    "div"
                );


            circle.className =
                unlocked
                    ? "stamp-circle unlocked"
                    : "stamp-circle locked";


            const inner =
                document.createElement(
                    "div"
                );


            inner.className =
                "stamp-inner";


            const code =
                document.createElement(
                    "span"
                );


            code.className =
                "stamp-code";


            code.textContent =
                state.code;


            inner.appendChild(
                code
            );


            circle.appendChild(
                inner
            );


            if (unlocked) {

                const check =
                    document.createElement(
                        "span"
                    );


                check.className =
                    "stamp-check";


                check.textContent =
                    "✓";


                circle.appendChild(
                    check
                );

            } else {

                const lock =
                    document.createElement(
                        "span"
                    );


                lock.className =
                    "stamp-lock";


                lock.textContent =
                    "○";


                circle.appendChild(
                    lock
                );

            }


            const name =
                document.createElement(
                    "span"
                );


            name.className =
                "stamp-name";


            name.textContent =
                state.name;


            stamp.appendChild(
                circle
            );


            stamp.appendChild(
                name
            );


            container.appendChild(
                stamp
            );

        }
    );

}


/* =========================================================
   NORMALIZE STATE NAME
========================================================= */

function normalizeStateName(
    state
) {

    return String(
        state || ""
    )
        .trim()
        .replace(
            /\s+/g,
            " "
        )
        .toUpperCase();

}


/* =========================================================
   POSTCARDS
========================================================= */

function renderPostcards(
    data
) {

    const container =
        document.getElementById(
            "postcardsContainer"
        );


    if (!container) {

        console.warn(
            "postcardsContainer element not found."
        );

        return;

    }


    container.innerHTML =
        "";


    const postcards =
        Array.isArray(
            data.postcards
        )
            ? data.postcards
            : [];


    if (
        postcards.length === 0
    ) {

        container.innerHTML =
            '<div class="empty-postcards">' +

                '<div class="empty-postcard-card">' +

                    '<div class="empty-postcard-icon">' +
                        '🖼' +
                    '</div>' +

                    '<div class="empty-postcard-line"></div>' +

                    '<div class="empty-postcard-line short"></div>' +

                '</div>' +

                '<h3>' +
                    'No postcards collected yet' +
                '</h3>' +

                '<p>' +
                    'Redeem postcards from the ' +
                    'MY GO rewards store to ' +
                    'preserve your travel memories.' +
                '</p>' +

            '</div>';

        return;

    }


    const grid =
        document.createElement(
            "div"
        );


    grid.className =
        "postcards-grid";


    postcards.forEach(
        function (postcard) {

            if (
                !postcard ||
                typeof postcard !== "object"
            ) {

                return;

            }


            const card =
                document.createElement(
                    "div"
                );


            card.className =
                "postcard";


            const image =
                document.createElement(
                    "img"
                );


            image.className =
                "postcard-image";


            image.alt =
                postcard.place ||
                postcard.title ||
                "Malaysia postcard";


            const imageUrl =
                postcard.image_url ||
                postcard.imageUrl ||
                postcard.image ||
                "";


            if (imageUrl) {

                image.src =
                    imageUrl;

            } else {

                image.src =
                    createPlaceholderImage();

            }


            image.onerror =
                function () {

                    this.onerror =
                        null;

                    this.src =
                        createPlaceholderImage();

                };


            const body =
                document.createElement(
                    "div"
                );


            body.className =
                "postcard-body";


            const stamp =
                document.createElement(
                    "div"
                );


            stamp.className =
                "postcard-mini-stamp";


            stamp.textContent =
                "MY GO";


            const place =
                document.createElement(
                    "strong"
                );


            place.className =
                "postcard-place";


            place.textContent =
                postcard.place ||
                postcard.title ||
                "Malaysia";


            const state =
                document.createElement(
                    "span"
                );


            state.className =
                "postcard-state";


            state.textContent =
                postcard.state ||
                "MALAYSIA";


            const collected =
                document.createElement(
                    "span"
                );


            collected.className =
                "postcard-collected";


            collected.textContent =
                "✓ COLLECTED";


            body.appendChild(
                stamp
            );


            body.appendChild(
                place
            );


            body.appendChild(
                state
            );


            body.appendChild(
                collected
            );


            card.appendChild(
                image
            );


            card.appendChild(
                body
            );


            grid.appendChild(
                card
            );

        }
    );


    container.appendChild(
        grid
    );

}


/* =========================================================
   ACHIEVEMENTS
========================================================= */

function renderAchievements(
    data
) {

    const level =
        Number(
            data.level
        ) || 1;


    const xp =
        Number(
            data.xp
        ) || 0;


    const attractions =
        Number(
            data.visitedAttractions
        ) || 0;


    const trails =
        Number(
            data.visitedTrails
        ) || 0;


    const states =
        Number(
            data.visitedStates
        ) || 0;


    const badges =
        Number(
            data.unlockedBadges
        ) || 0;


    const postcards =
        Array.isArray(
            data.postcards
        )
            ? data.postcards.length
            : 0;


    setText(
        "achievementLevel",
        "LEVEL " +
        level +
        " TRAVELLER"
    );


    setText(
        "achievementXp",
        formatNumber(
            xp
        )
    );


    setText(
        "achievementAttractions",
        attractions +
        " visited"
    );


    setText(
        "achievementTrails",
        trails +
        " completed"
    );


    setText(
        "achievementStates",
        states +
        " / 16 visited"
    );


    setText(
        "achievementBadges",
        badges +
        " unlocked"
    );


    setText(
        "achievementPostcards",
        postcards +
        " collected"
    );

}


/* =========================================================
   PAGE NAVIGATION
========================================================= */

function goToPage(
    index
) {

    if (
        !Number.isInteger(
            index
        )
    ) {

        index =
            Number(
                index
            );

    }


    if (
        index < 0 ||
        index >= PAGE_NAMES.length
    ) {

        return;

    }


    currentPage =
        index;


    passportPages.forEach(
        function (
            page,
            pageIndex
        ) {

            page.classList.remove(
                "active"
            );

            page.classList.remove(
                "previous"
            );

            page.classList.remove(
                "next"
            );


            if (
                pageIndex ===
                currentPage
            ) {

                page.classList.add(
                    "active"
                );

            } else if (
                pageIndex <
                currentPage
            ) {

                page.classList.add(
                    "previous"
                );

            } else {

                page.classList.add(
                    "next"
                );

            }

        }
    );


    pageDots.forEach(
        function (
            dot,
            dotIndex
        ) {

            dot.classList.toggle(
                "active",
                dotIndex ===
                currentPage
            );

        }
    );


    if (previousBtn) {

        previousBtn.disabled =
            currentPage === 0;

    }


    if (nextBtn) {

        nextBtn.disabled =
            currentPage ===
            PAGE_NAMES.length - 1;

    }


    if (pageCounter) {

        pageCounter.textContent =
            (currentPage + 1) +
            " / " +
            PAGE_NAMES.length;

    }

}


/* =========================================================
   NEXT PAGE
========================================================= */

function nextPage() {

    if (
        currentPage <
        PAGE_NAMES.length - 1
    ) {

        goToPage(
            currentPage + 1
        );

    }

}


/* =========================================================
   PREVIOUS PAGE
========================================================= */

function previousPage() {

    if (
        currentPage > 0
    ) {

        goToPage(
            currentPage - 1
        );

    }

}


/* =========================================================
   TOUCH SWIPE START
========================================================= */

function handleTouchStart(
    event
) {

    if (
        event.changedTouches &&
        event.changedTouches.length > 0
    ) {

        touchStartX =
            event.changedTouches[0]
                .screenX;

    }

}


/* =========================================================
   TOUCH SWIPE END
========================================================= */

function handleTouchEnd(
    event
) {

    if (
        event.changedTouches &&
        event.changedTouches.length > 0
    ) {

        touchEndX =
            event.changedTouches[0]
                .screenX;

    }


    handleSwipe();

}


/* =========================================================
   HANDLE SWIPE
========================================================= */

function handleSwipe() {

    const distance =
        touchEndX -
        touchStartX;


    const minimumSwipe =
        50;


    if (
        Math.abs(
            distance
        ) <
        minimumSwipe
    ) {

        return;

    }


    if (
        distance < 0
    ) {

        nextPage();

    } else {

        previousPage();

    }

}


/* =========================================================
   KEYBOARD
========================================================= */

function handleKeyboard(
    event
) {

    if (
        event.key ===
        "ArrowRight"
    ) {

        nextPage();

    }


    if (
        event.key ===
        "ArrowLeft"
    ) {

        previousPage();

    }

}


/* =========================================================
   REFRESH
========================================================= */

function refreshPassport() {

    console.log(
        "Refreshing passport..."
    );


    loadPassport();

}


/* =========================================================
   SHARE
========================================================= */

async function sharePassport() {

    const currentUrl =
        window.location.href;


    const shareText =
        "My MY GO Digital Travel Passport 🇲🇾\n\n" +
        "View my digital passport:\n" +
        currentUrl;


    try {

        if (
            navigator.share
        ) {

            await navigator.share(
                {
                    title:
                        "MY GO Digital Travel Passport",

                    text:
                        shareText,

                    url:
                        currentUrl
                }
            );

        } else if (
            navigator.clipboard &&
            navigator.clipboard.writeText
        ) {

            await navigator.clipboard.writeText(
                currentUrl
            );


            alert(
                "Passport link copied to clipboard."
            );

        } else {

            alert(
                currentUrl
            );

        }

    } catch (error) {

        if (
            error &&
            error.name ===
            "AbortError"
        ) {

            console.log(
                "Share cancelled by user."
            );

            return;

        }


        console.error(
            "Share error:",
            error
        );

    }

}


/* =========================================================
   SET TEXT HELPER
========================================================= */

function setText(
    elementId,
    value
) {

    const element =
        document.getElementById(
            elementId
        );


    if (!element) {

        console.warn(
            "Element #" +
            elementId +
            " was not found."
        );

        return;

    }


    element.textContent =
        value;

}


/* =========================================================
   FORMAT NUMBER
========================================================= */

function formatNumber(
    number
) {

    const numericValue =
        Number(
            number
        );


    if (
        !Number.isFinite(
            numericValue
        )
    ) {

        return "0";

    }


    return numericValue.toLocaleString();

}


/* =========================================================
   FORMAT ROLE
========================================================= */

function formatRole(
    role
) {

    if (!role) {

        return "User";

    }


    return String(
        role
    )
        .replace(
            /_/g,
            " "
        )
        .replace(
            /\b\w/g,
            function (letter) {
                return letter.toUpperCase();
            }
        );

}


/* =========================================================
   CREATE MRZ NAME
========================================================= */

function createMrzName(
    name
) {

    return String(
        name || "TRAVELLER"
    )
        .toUpperCase()
        .replace(
            /[^A-Z0-9 ]/g,
            ""
        )
        .replace(
            /\s+/g,
            "<"
        )
        .substring(
            0,
            24
        );

}


/* =========================================================
   CREATE PLACEHOLDER IMAGE
========================================================= */

function createPlaceholderImage() {

    const svg =
        '<svg ' +
        'xmlns="http://www.w3.org/2000/svg" ' +
        'width="700" ' +
        'height="450" ' +
        'viewBox="0 0 700 450">' +

            '<rect ' +
            'width="700" ' +
            'height="450" ' +
            'fill="#F8F3E8"/>' +

            '<rect ' +
            'x="18" ' +
            'y="18" ' +
            'width="664" ' +
            'height="414" ' +
            'fill="none" ' +
            'stroke="#D6B45A" ' +
            'stroke-width="2"/>' +

            '<circle ' +
            'cx="350" ' +
            'cy="185" ' +
            'r="70" ' +
            'fill="none" ' +
            'stroke="#641C2A" ' +
            'stroke-width="3"/>' +

            '<text ' +
            'x="350" ' +
            'y="195" ' +
            'text-anchor="middle" ' +
            'font-family="Arial" ' +
            'font-size="55" ' +
            'font-weight="bold" ' +
            'fill="#641C2A">' +
            'MY GO' +
            '</text>' +

            '<text ' +
            'x="350" ' +
            'y="280" ' +
            'text-anchor="middle" ' +
            'font-family="Arial" ' +
            'font-size="22" ' +
            'letter-spacing="5" ' +
            'fill="#766D61">' +
            'MALAYSIA' +
            '</text>' +

        '</svg>';


    return (
        "data:image/svg+xml;charset=UTF-8," +
        encodeURIComponent(
            svg
        )
    );

}


/* =========================================================
   INITIALIZE EVENT LISTENERS
========================================================= */

function initializeEventListeners() {

    console.log(
        "Initializing passport event listeners..."
    );


    if (previousBtn) {

        previousBtn.addEventListener(
            "click",
            previousPage
        );

    }


    if (nextBtn) {

        nextBtn.addEventListener(
            "click",
            nextPage
        );

    }


    pageDots.forEach(
        function (dot) {

            dot.addEventListener(
                "click",
                function () {

                    const index =
                        Number(
                            this.dataset.pageIndex
                        );


                    if (
                        Number.isInteger(
                            index
                        )
                    ) {

                        goToPage(
                            index
                        );

                    }

                }
            );

        }
    );


    if (refreshBtn) {

        refreshBtn.addEventListener(
            "click",
            refreshPassport
        );

    }


    if (shareBtn) {

        shareBtn.addEventListener(
            "click",
            sharePassport
        );

    }


    if (retryBtn) {

        retryBtn.addEventListener(
            "click",
            loadPassport
        );

    }


    document.addEventListener(
        "keydown",
        handleKeyboard
    );


    if (passportBook) {

        passportBook.addEventListener(
            "touchstart",
            handleTouchStart,
            {
                passive: true
            }
        );


        passportBook.addEventListener(
            "touchend",
            handleTouchEnd,
            {
                passive: true
            }
        );

    }


    console.log(
        "Passport event listeners initialized."
    );

}


/* =========================================================
   APPLICATION START
========================================================= */

document.addEventListener(
    "DOMContentLoaded",
    function () {

        console.log(
            "MY GO Digital Travel Passport starting..."
        );


        initializeDom();


        initializeEventListeners();


        /*
         * Explicitly start in loading state.
         */

        showLoading();


        /*
         * Load the shared passport.
         */

        loadPassport();

    }
);


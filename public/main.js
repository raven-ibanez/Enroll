// =========================================================
//  ENROLLMENT SYSTEM — SHARED JAVASCRIPT UTILITIES
//  Used by all HTML pages to call the backend API
// =========================================================

// Base URL for all API calls (same server that serves the HTML)
const API = '';  // empty string = same origin (http://localhost:3000)

// ---------------------------------------------------------
// apiPost(url, data)
//   Sends a POST request with JSON data.
//   Returns the parsed JSON response, or throws an error.
// ---------------------------------------------------------
async function apiPost(url, data) {
    const res = await fetch(API + url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(data)
    });
    const json = await res.json();
    if (!res.ok) throw new Error(json.error || 'Something went wrong.');
    return json;
}

// ---------------------------------------------------------
// apiGet(url)
//   Sends a GET request and returns the parsed JSON response.
// ---------------------------------------------------------
async function apiGet(url) {
    const res = await fetch(API + url);
    const json = await res.json();
    if (!res.ok) throw new Error(json.error || 'Something went wrong.');
    return json;
}

// ---------------------------------------------------------
// showAlert(elementId, message, type)
//   Shows an alert box with a message.
//   type = 'success' | 'error'
// ---------------------------------------------------------
function showAlert(elementId, message, type = 'error') {
    const el = document.getElementById(elementId);
    if (!el) return;
    el.textContent = message;
    el.className = `alert alert-${type}`;
    el.style.display = 'block';
    // Auto-scroll to the alert
    el.scrollIntoView({ behavior: 'smooth', block: 'center' });
}

// ---------------------------------------------------------
// hideAlert(elementId)
// ---------------------------------------------------------
function hideAlert(elementId) {
    const el = document.getElementById(elementId);
    if (el) el.style.display = 'none';
}

// ---------------------------------------------------------
// setLoading(buttonId, isLoading)
//   Changes the button text to a spinner while waiting for
//   an API response, then restores it.
// ---------------------------------------------------------
function setLoading(buttonId, isLoading, originalText = 'Submit') {
    const btn = document.getElementById(buttonId);
    if (!btn) return;
    btn.disabled = isLoading;
    btn.textContent = isLoading ? '⏳ Please wait...' : originalText;
}

const ad = location.pathname.split("/")[2] || "";
if (/^[a-z0-9_]{3,20}$/.test(ad)) {
  document.getElementById("baslik").textContent = `@${ad} seni davet ediyor`;
  document.getElementById("ac").href = `booktracker://u/${ad}`;
}

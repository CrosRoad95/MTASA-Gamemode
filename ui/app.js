(function () {
  "use strict";
  var player = null;
  var authMode = "login";
  var world = { propertyCatalog: [], properties: {}, propertyStatus: {}, bankCents: 0 };
  var propertyRentalSettings = { enabled: false, termDays: 7, ui: {} };
  var marketListings = [];
  var activities = null;
  var fireIncidents = [];
  var parkingPanelData = null;
  var organizationInvites = [];
  var organizationMessages = [];
  var organizationTreasury = { balanceCents: 0, transactions: [], canWithdraw: false };
  var organizationRoster = { members: [], canManage: false };
  var organizationFleet = { vehicles: [], availableVehicles: [], canManage: false };
  var playerEvents = [];
  var activePlayerQuiz = null;
  var playerQuizTimer = null;
  var communitySuggestions = { suggestions: [], categories: {}, statuses: {}, canModerate: false };
  var businessesData = { businesses: [], myBusiness: null };
  var organizationChatSettings = { maxLength: 240, historyLimit: 40 };
  var propertyStorage = false;
  var factions = {
    police: "Policja",
    fire: "Straż pożarna",
    ems: "Pogotowie ratunkowe",
  };
  var jobs = [];
  var jobSkills = [];
  var jobRuns = [];
  var jobCompetition = [];
  var jobCompetitionRewards = [];
  var jobCompetitionEndsAt = "";
  var achievementRows = [];
  var dailyContractDate = "";
  var dailyContractRows = [];
  var cityProjectPeriod = "";
  var cityProjectRows = [];
  var farmWorkerMaxUsername = 24;
  var skillCatalog = {};
  var skillProgress = {};
  var activityHubFilter = "all";
  var items = [];
  var clothes = [];
  var serverNameLimit = 64;
  var phoneSettings = { numberDigits: 12, maxMessageLength: 280 };
  var phoneContactsByNumber = Object.create(null);
  var adminPage = document.getElementById("page-admin");
  var adminContent = document.getElementById("admin-panel-content");
  if (adminPage && adminContent) {
    adminPage.classList.remove("page", "hidden");
    adminContent.appendChild(adminPage);
  }
  function esc(v) {
    return String(v == null ? "" : v).replace(/[&<>"']/g, function (c) {
      return {
        "&": "&amp;",
        "<": "&lt;",
        ">": "&gt;",
        '"': "&quot;",
        "'": "&#39;",
      }[c];
    });
  }
  function cash(cents) {
    return new Intl.NumberFormat("pl-PL", {
      style: "currency",
      currency: "PLN",
    }).format((Number(cents) || 0) / 100);
  }
  window.setServerName = function (value) {
    var name = String(value || "San Andreas RPG").trim().slice(0, serverNameLimit);
    if (!name) name = "San Andreas RPG";
    document.title = name;
    document.getElementById("auth-server-name").textContent = name;
    document.getElementById("dashboard-server-name").textContent = name;
    var initials = name.split(/\s+/).slice(0, 2).map(function (part) {
      return part.charAt(0);
    }).join("").toUpperCase();
    document.getElementById("server-mark").textContent = initials || name.slice(0, 2).toUpperCase();
  };
  function applyThemeColors(colors) {
    colors = colors || {};
    function normalized(value, fallback) {
      return /^#[0-9a-f]{6}$/i.test(String(value || "")) ? value : fallback;
    }
    function rgba(hex, alpha) {
      var value = parseInt(hex.slice(1), 16);
      return "rgba(" + ((value >> 16) & 255) + "," + ((value >> 8) & 255) + "," + (value & 255) + "," + alpha + ")";
    }
    var primary = normalized(colors.primary, "#3689E7");
    var secondary = normalized(colors.secondary, "#9B7AF6");
    var rootStyle = document.documentElement.style;
    var opacity = colors.opacity || {};
    rootStyle.setProperty("--primary", primary);
    rootStyle.setProperty("--primary-soft", rgba(primary, Number(opacity.primarySoft) || 0.16));
    rootStyle.setProperty("--primary-glow", rgba(primary, Number(opacity.primaryGlow) || 0.22));
    rootStyle.setProperty("--primary-border", rgba(primary, Number(opacity.primaryBorder) || 0.55));
    rootStyle.setProperty("--secondary", secondary);
    rootStyle.setProperty("--secondary-soft", rgba(secondary, Number(opacity.secondarySoft) || 0.16));
    rootStyle.setProperty("--secondary-glow", rgba(secondary, Number(opacity.secondaryGlow) || 0.18));
    rootStyle.setProperty("--secondary-border", rgba(secondary, Number(opacity.secondaryBorder) || 0.55));
    Object.keys(colors.palette || {}).forEach(function (name) {
      var cssName = "--ui-" + name.replace(/[A-Z]/g, function (letter) {
        return "-" + letter.toLowerCase();
      });
      rootStyle.setProperty(cssName, colors.palette[name]);
    });
  }
  window.applyServerUi = function (settings, accountSettings, presentation, theme) {
    settings = settings || {};
    accountSettings = accountSettings || {};
    farmWorkerMaxUsername = Number(accountSettings.maxUsername) || farmWorkerMaxUsername;
    presentation = presentation || {};
    theme = theme || {};
    applyThemeColors({
      primary: theme.primary,
      secondary: theme.secondary,
      opacity: theme.opacity,
      palette: presentation.palette,
    });
    serverNameLimit = Number(settings.serverNameMaxLength) || 64;
    var subtitle = document.getElementById("server-subtitle");
    var eyebrow = document.getElementById("auth-eyebrow");
    if (subtitle && settings.subtitle) subtitle.textContent = settings.subtitle;
    if (eyebrow && settings.authEyebrow) eyebrow.textContent = settings.authEyebrow;
    var rootStyle = document.documentElement.style;
    if (settings.fontFamily) rootStyle.setProperty("--ui-font-family", settings.fontFamily);
    if (settings.headingFontFamily) rootStyle.setProperty("--ui-heading-font-family", settings.headingFontFamily);
    Object.keys(settings.layout || {}).forEach(function (name) {
      var value = Number(settings.layout[name]);
      if (!Number.isFinite(value) || value <= 0) return;
      var cssName = "--ui-layout-" + name.replace(/[A-Z]/g, function (letter) {
        return "-" + letter.toLowerCase();
      });
      rootStyle.setProperty(cssName, value + "px");
    });
    ["username", "password", "confirm-password"].forEach(function (id) {
      var input = document.getElementById(id);
      if (!input) return;
      var maxLength = id === "username" ? accountSettings.maxUsername : accountSettings.maxPassword;
      if (Number(maxLength) > 0) input.maxLength = Number(maxLength);
    });
  };
  window.applyControls = function (controls) {
    controls = controls || {};
    document.querySelectorAll("[data-control]").forEach(function (element) {
      var name = element.dataset.control;
      if (controls[name]) element.textContent = String(controls[name]).toUpperCase();
    });
  };
  window.applyPhoneConfig = function (settings) {
    settings = settings || {};
    phoneSettings.numberDigits = Number(settings.numberDigits) || 12;
    phoneSettings.maxMessageLength = Number(settings.maxMessageLength) || 280;
  };
  window.applyRoleplayConfig = function (settings) {
    settings = settings || {};
    var labels = settings.ui || {};
    var values = {
      "roleplay-nav-label": labels.navLabel,
      "roleplay-title": labels.title,
      "roleplay-description": labels.description,
      "roleplay-quick-title": labels.quickTitle,
      "roleplay-quick-description": labels.quickDescription,
      "roleplay-message-label": labels.messageLabel,
    };
    Object.keys(values).forEach(function (id) {
      var element = document.getElementById(id);
      if (element && values[id]) element.textContent = values[id];
    });
    var input = document.getElementById("roleplay-message");
    if (input) {
      input.maxLength = Math.max(1, Number(settings.messageMaxLength) || 180);
      input.placeholder = labels.messagePlaceholder || "Co mówi lub robi Twoja postać?";
    }
    var buttonLabels = [labels.sayLabel, labels.meLabel, labels.doLabel, labels.tryLabel];
    document.querySelectorAll("#page-interactions .roleplay-actions button").forEach(function (button, index) {
      if (buttonLabels[index]) button.textContent = buttonLabels[index];
    });
    var visible = settings.enabled !== false;
    document.getElementById("roleplay-nav").style.display = visible ? "" : "none";
    document.getElementById("page-interactions").style.display = visible ? "" : "none";
    document.getElementById("roleplay-quick-title").parentElement.style.display = visible ? "" : "none";
  };
  window.applyCrimeConfig = function (settings) {
    settings = settings || {};
    var labels = settings.ui || {};
    var values = {
      "crime-nav-label": labels.navLabel,
      "crime-eyebrow": labels.eyebrow,
      "crime-title": labels.title,
      "crime-description": labels.description,
      "crime-alert-info": labels.alertInfo,
      "crime-card-title": labels.cardTitle,
      "crime-footnote": labels.footnote,
      "crime-help-text": labels.helpText,
      "crime-quick-title": labels.navLabel,
      "crime-quick-description": labels.quickDescription,
      "crime-start-button": labels.buttonLabel,
    };
    Object.keys(values).forEach(function (id) {
      var element = document.getElementById(id);
      if (element && values[id]) element.textContent = values[id];
    });
    var requirement = document.getElementById("crime-police-requirement");
    if (requirement && labels.policeRequirement) {
      requirement.textContent = labels.policeRequirement.replace("{count}", String(Math.max(0, Number(settings.minimumPoliceOnDuty) || 0)));
    }
    var duration = document.getElementById("crime-duration-label");
    if (duration && labels.durationLabel) {
      duration.textContent = labels.durationLabel.replace("{seconds}", String(Math.ceil((Number(settings.durationMs) || 0) / 1000)));
    }
    var reward = document.getElementById("crime-reward-label");
    if (reward && labels.rewardLabel) {
      reward.textContent = labels.rewardLabel
        .replace("{minimum}", cash(settings.minimumRewardCents))
        .replace("{maximum}", cash(settings.maximumRewardCents));
    }
    var storeList = document.getElementById("crime-store-list");
    if (storeList) {
      var stores = Array.isArray(settings.stores) ? settings.stores : [];
      storeList.innerHTML = stores.length
        ? '<strong>Punkty napadów</strong><div class="crime-store-chips">' + stores.map(function (store, index) {
          return '<div class="crime-store-chip" data-crime-store-key="' + esc(store && store.key || "") + '">' +
            '<strong>' + esc(store && store.label || "Sklep 24/7") + '</strong><em>Dostępny</em>' +
            '<button class="secondary" onclick="window.setCrimeWaypoint(' + (index + 1) + ')">Mapa</button></div>';
        }).join("") + '</div><small>Zaznacz sklep na mapie, podejdź pieszo i rozpocznij napad. Maksymalnie ' +
          Math.max(1, Number(settings.maximumConcurrentRobberies) || 10) + ' napadów może trwać jednocześnie.</small>'
        : '<small>Lista punktów napadów nie została skonfigurowana.</small>';
    }
    var visible = settings.enabled !== false;
    document.getElementById("crime-nav").style.display = visible ? "" : "none";
    document.getElementById("page-crime").style.display = visible ? "" : "none";
    document.getElementById("crime-quick-title").parentElement.style.display = visible ? "" : "none";
  };
  window.updateCrimeStatus = function (statuses) {
    var rows = Array.isArray(statuses) ? statuses : [];
    document.querySelectorAll("#crime-store-list .crime-store-chip[data-crime-store-key]").forEach(function (storeNode) {
      var key = storeNode.getAttribute("data-crime-store-key");
      var status = rows.find(function (row) { return String(row.key) === key; });
      var badge = storeNode.querySelector("em");
      if (!badge) return;
      if (!status) {
        badge.dataset.active = "1";
        badge.textContent = "Brak statusu";
      } else if (status.active) {
        badge.dataset.active = "1";
        badge.dataset.cooldownSeconds = "0";
        badge.textContent = "Napad w toku";
      } else if (Number(status.cooldownSeconds) > 0) {
        badge.dataset.active = "0";
        badge.dataset.cooldownSeconds = String(Math.floor(Number(status.cooldownSeconds)));
        var seconds = Number(badge.dataset.cooldownSeconds);
        badge.textContent = "Przerwa " + Math.floor(seconds / 60) + ":" + ("0" + (seconds % 60)).slice(-2);
      } else {
        badge.dataset.active = "0";
        badge.dataset.cooldownSeconds = "0";
        badge.textContent = "Dostępny";
      }
    });
    if (!window.crimeStatusTimer) {
      window.crimeStatusTimer = setInterval(function () {
        document.querySelectorAll("#crime-store-list [data-crime-store-key] em").forEach(function (badge) {
          if (badge.dataset.active === "1") return;
          var seconds = Math.max(0, Number(badge.dataset.cooldownSeconds) || 0);
          if (seconds > 0) seconds -= 1;
          badge.dataset.cooldownSeconds = String(seconds);
          badge.textContent = seconds > 0
            ? "Przerwa " + Math.floor(seconds / 60) + ":" + ("0" + (seconds % 60)).slice(-2)
            : "Dostępny";
        });
      }, 1000);
    }
  };
  window.setCrimeWaypoint = function (storeIndex) {
    send("setCrimeWaypoint", Math.max(1, Math.floor(Number(storeIndex) || 0)));
  };
  window.applyPropertyRentalConfig = function (settings) {
    propertyRentalSettings = settings || propertyRentalSettings;
    propertyRentalSettings.ui = propertyRentalSettings.ui || {};
    var description = document.getElementById("property-page-description");
    var hint = document.getElementById("property-rental-hint");
    var help = document.getElementById("property-rental-help");
    if (description && propertyRentalSettings.ui.pageDescription) {
      description.textContent = propertyRentalSettings.ui.pageDescription;
    }
    if (hint) {
      hint.textContent = propertyRentalSettings.enabled
        ? propertyRentalSettings.ui.rentalHint || ""
        : propertyRentalSettings.ui.disabledStatus || "";
    }
    if (help && propertyRentalSettings.ui.helpText) {
      help.textContent = propertyRentalSettings.ui.helpText;
    }
    renderProperties();
  };
  function send(action, value) {
    if (window.mta) mta.triggerEvent("rpg:uiAction", action, value);
  }
  window.auth = function (mode) {
    mode = mode || authMode;
    var password = document.getElementById("password").value;
    if (
      mode === "register" &&
      password !== document.getElementById("confirm-password").value
    ) {
      window.authResult(false, "Hasła nie są takie same.");
      return;
    }
    if (window.mta)
      mta.triggerEvent(
        "rpg:uiAction",
        "auth",
        mode,
        document.getElementById("username").value.trim(),
        password,
      );
  };
  window.setAuthMode = function (mode) {
    authMode = mode === "register" ? "register" : "login";
    var registering = authMode === "register";
    document.getElementById("confirm-password-wrap").classList.toggle("hidden", !registering);
    document.getElementById("auth-login-tab").classList.toggle("active", !registering);
    document.getElementById("auth-register-tab").classList.toggle("active", registering);
    document.getElementById("auth-title").textContent = registering ? "Utwórz konto" : "Zaloguj się";
    document.getElementById("auth-description").textContent = registering
      ? "Wybierz login i utwórz hasło do swojej postaci."
      : "Zaloguj się, aby wrócić do miasta.";
    document.getElementById("auth-submit").textContent = registering
      ? "Zarejestruj konto"
      : "Zaloguj się";
    document.getElementById("auth-message").textContent = "";
  };
  window.authResult = function (ok, msg) {
    var e = document.getElementById("auth-message");
    if (e) e.textContent = msg || "";
  };
  window.showAuth = function () {
    document.getElementById("auth").classList.remove("hidden");
    document.getElementById("player-panel").classList.add("hidden");
    document.getElementById("admin-panel").classList.add("hidden");
    document.getElementById("dashboard").classList.add("hidden");
    window.setAuthMode("login");
  };
  window.showDashboard = function (data) {
    document.getElementById("auth").classList.add("hidden");
    document.getElementById("player-panel").classList.add("hidden");
    document.getElementById("admin-panel").classList.add("hidden");
    document.getElementById("dashboard").classList.remove("hidden");
    window.updateProfile(data);
    window.navigate("overview");
  };
  window.showDashboardView = function (page) {
    if (page === "admin") return window.showAdminPanel();
    document.getElementById("auth").classList.add("hidden");
    document.getElementById("player-panel").classList.add("hidden");
    document.getElementById("admin-panel").classList.add("hidden");
    document.getElementById("dashboard").classList.remove("hidden");
    window.navigate(page || "overview");
  };
  window.showPlayerPanel = function () {
    document.getElementById("auth").classList.add("hidden");
    document.getElementById("admin-panel").classList.add("hidden");
    document.getElementById("dashboard").classList.add("hidden");
    document.getElementById("player-panel").classList.remove("hidden");
    renderPlayerPanel();
  };
  window.openDashboardPage = function (page) {
    if (page === "admin" && (!player || Number(player.adminRank) < 1)) return;
    window.showDashboardView(page || "overview");
  };
  window.showAdminPanel = function () {
    if (!player || Number(player.adminRank) < 1) return;
    document.getElementById("auth").classList.add("hidden");
    document.getElementById("player-panel").classList.add("hidden");
    document.getElementById("dashboard").classList.add("hidden");
    document.getElementById("admin-panel").classList.remove("hidden");
    document.querySelectorAll(".nav").forEach(function (entry) {
      entry.classList.toggle("active", entry.id === "admin-nav");
    });
    if (Number(player.adminRank) >= 2) send("requestRuntimeMetrics");
  };
  window.updateRuntimeMetrics = function (data, history) {
    var node = document.getElementById("runtime-metrics");
    if (!node) return;
    var ready = data.databaseReady ? "Połączona" : "Niedostępna";
    node.innerHTML = "<span>Gracze: <strong>" + Number(data.playerCount || 0) + " / " + Number(data.maxPlayers || 0) +
      "</strong></span><span>MySQL: <strong>" + ready + "</strong></span><span>Aktywne SQL: <strong>" +
      Number(data.activeQueries || 0) + "</strong></span><span>Oczekujące SQL: <strong>" + Number(data.queuedQueries || 0) +
      "</strong></span><span>Oczekiwanie SQL śr. / maks.: <strong>" + Number(data.averageQueueWaitMs || 0) + " / " +
      Number(data.maxQueueWaitMs || 0) + " ms</strong></span><span>Zapytania w minucie: <strong>" + Number(data.queriesInWindow || 0) +
      "</strong></span><span>Średnie / maks. opóźnienie: <strong>" + Number(data.averageLatencyMs || 0) + " / " +
      Number(data.maxLatencyMs || 0) + " ms</strong></span><span>Błędy: <strong>" + Number(data.failedQueries || 0) + "</strong></span>";
    node.innerHTML += "<span>Odrzucone przez limit kolejki: <strong>" + Number(data.rejectedQueries || 0) + "</strong></span>";
    if (Number.isFinite(Number(data.residentMemoryMiB)) && Number.isFinite(Number(data.privateMemoryMiB))) {
      node.innerHTML += "<span>RAM procesu RSS / prywatna: <strong>" + Number(data.residentMemoryMiB).toFixed(1) + " / " +
        Number(data.privateMemoryMiB).toFixed(1) + " MiB</strong></span>";
    }
    var samples = Array.isArray(history) ? history.slice().reverse() : [];
    function renderBars(elementId, field, normalize, className) {
      var chart = document.getElementById(elementId);
      if (!chart) return;
      var values = samples.map(function (sample) { return Math.max(0, Number(sample[field]) || 0); });
      var maximum = Math.max(1, normalize || Math.max.apply(Math, values));
      chart.innerHTML = values.map(function (value, index) {
        var height = Math.max(3, Math.min(100, Math.round(value / maximum * 100)));
        var label = field === "online_players"
          ? value + " / " + Number(samples[index].max_players || 0) + " graczy"
          : value + " ms średniego opóźnienia";
        return '<span class="runtime-bar ' + className + '" style="height:' + height + '%" title="' +
          esc(label + " · " + (samples[index].captured_at || "")) + '" aria-hidden="true"></span>';
      }).join("");
    }
    var playerScale = Math.max(1, Number(data.maxPlayers) || 500);
    renderBars("runtime-player-history", "online_players", playerScale, "player-bar");
    renderBars("runtime-sql-history", "average_latency_ms", 0, "sql-bar");
    var caption = document.getElementById("runtime-history-caption");
    if (caption) caption.textContent = samples.length
      ? "Zapisane próbki: " + samples.length + " · najstarsza pokazana próbka od " + (samples[0].captured_at || "")
      : "Próbki będą widoczne po pierwszej minucie działania serwera.";
  };
  function isPageVisible(page) {
    var element = document.getElementById("page-" + page);
    return !!element && !element.classList.contains("hidden");
  }
  function renderVisibleProfileViews() {
    if (isPageVisible("activityHub")) renderActivityHub();
    if (isPageVisible("jobs")) renderJobs();
    if (isPageVisible("skills")) renderSkills();
    if (isPageVisible("inventory")) renderItems();
    if (isPageVisible("vehicles")) renderVehicles();
    if (isPageVisible("factions")) renderFactions();
    if (isPageVisible("properties")) renderProperties();
    if (isPageVisible("organization")) renderOrganization();
    if (isPageVisible("playerEvents")) renderPlayerEvents();
    if (isPageVisible("businesses")) renderBusinesses();
    var panel = document.getElementById("player-panel");
    if (panel && !panel.classList.contains("hidden")) renderPlayerPanel();
  }
  function renderActivityHub() {
    var summary = document.getElementById("activity-hub-summary");
    var next = document.getElementById("activity-hub-next");
    var grid = document.getElementById("activity-hub-grid");
    if (!summary || !next || !grid || !player) return;

    var level = Math.max(1, Number(player.level) || 1);
    var skillCount = Object.keys(skillCatalog || {}).length;
    var learnedSkills = Object.keys(player.skillProgress || {}).length;
    var availableJobs = jobs.filter(function (job) { return Number(job[2]) <= level; }).length;
    var workModeCount = jobs.filter(function (job) { return job[6] === true; }).length;
    var lockedJobs = Math.max(0, jobs.length - availableJobs);
    var shift = player.jobWorkProgress;
    var currentJob = player.job ? jobs.find(function (job) { return job[0] === player.job; }) : null;
    var nextTitle, nextText, nextPage, nextButton;
    if (shift) {
      nextTitle = "Dokończ rozpoczętą zmianę";
      nextText = (currentJob ? currentJob[1] : "Twoja praca") + " · wykonano " +
        Math.max(0, Number(shift.done) || 0) + " z " + Math.max(1, Number(shift.total) || 1) + " zadań. Kontynuuj obowiązki, aby odebrać wypłatę.";
      nextPage = "jobs";
      nextButton = "Wróć do pracy";
    } else if (!currentJob) {
      nextTitle = "Wybierz sposób zarabiania";
      nextText = availableJobs + " prac jest dostępnych na Twoim poziomie. Część to trasy, a " + workModeCount + " zawodów rozlicza konkretne zadania lub aktywną zmianę.";
      nextPage = "jobs";
      nextButton = "Porównaj zawody";
    } else if (!player.licenses || !player.licenses.B) {
      nextTitle = "Odblokuj więcej tras";
      nextText = "Prawo jazdy kategorii B otwiera kolejne możliwości transportowe i ułatwia poruszanie się między systemami miasta.";
      nextPage = "licenses";
      nextButton = "Sprawdź egzamin";
    } else {
      nextTitle = "Zaplanuj kolejny cel";
      nextText = "Zlecenia dnia, projekty miasta i aktywności graczy pozwalają robić postępy także poza zwykłą pracą.";
      nextPage = "dailyContracts";
      nextButton = "Zobacz zlecenia";
    }
    summary.innerHTML = [
      { value: jobs.length, label: "zawodów", note: lockedJobs ? lockedJobs + " wymaga wyższego poziomu" : "wszystkie dostępne" },
      { value: workModeCount, label: "prac zadaniowych", note: "zmiany i realne obowiązki" },
      { value: skillCount, label: "specjalizacji", note: learnedSkills + " już rozpoczętych" },
      { value: level, label: "poziom postaci", note: player.job ? "aktywna praca: " + (currentJob ? currentJob[1] : player.job) : "możesz zmienić ścieżkę" },
    ].map(function (stat) {
      return '<article class="activity-hub-stat"><strong>' + esc(stat.value) + '</strong><span>' + esc(stat.label) + '</span><small>' + esc(stat.note) + '</small></article>';
    }).join("");
    next.className = "activity-hub-next" + (shift ? " is-active" : "");
    next.innerHTML = '<div><div class="eyebrow">NASTĘPNY KROK</div><h3>' + esc(nextTitle) + '</h3><p>' + esc(nextText) +
      '</p></div><button class="primary" onclick="navigate(\'' + nextPage + '\')">' + esc(nextButton) + '</button>';

    var routes = [
      { key: "jobs", category: "work", icon: "▣", title: "Prace i zawody", status: player.job ? "W toku" : "Wybierz pracę",
        text: "Porównaj przewozy, pracę zadaniową, zawody firmowe i służby. Podejmuj trasy solo lub dołączaj do drugiej osoby.",
        detail: availableJobs + " dostępnych" + (lockedJobs ? " · " + lockedJobs + " od poziomu wyżej" : ""), page: "jobs", action: "Otwórz tablicę prac" },
      { key: "farming", category: "work", icon: "♧", title: "Gospodarstwo", status: "Rozwijaj własną produkcję",
        text: "Dzierżaw pola, planuj sezon, hoduj zwierzęta, obsługuj maszyny i przetwarzaj surowce w gotowe towary.",
        detail: "uprawy · sady · hodowla · giełda", page: "farming", action: "Wejdź na farmę" },
      { key: "businesses", category: "work", icon: "▤", title: "Firmy graczy", status: businessesData.myBusiness ? "Masz relację z firmą" : "Dołącz albo załóż firmę",
        text: "Szukaj zatrudnienia, obsługuj klientów, zaopatruj sklepy i stacje albo prowadź własny oddział.",
        detail: businessesData.businesses.length + " aktywnych firm · umowy · zmiany · dostawy", page: "businesses", action: "Przeglądaj firmy" },
      { key: "factions", category: "work", icon: "✚", title: "Frakcje publiczne", status: player.faction ? (player.onDuty ? "Na służbie" : "Jesteś we frakcji") : "Złóż podanie",
        text: "Dołącz do policji, ratowników lub straży pożarnej. Służby obsługują zgłoszenia i realne zdarzenia graczy.",
        detail: "rekrutacja · szkolenia · zgłoszenia", page: "factions", action: "Sprawdź frakcje" },
      { key: "activities", category: "world", icon: "⚒", title: "Aktywności i rzemiosło", status: "Graj we własnym tempie",
        text: "Łów ryby, twórz przedmioty i potrawy, zbieraj zasoby oraz rozwijaj specjalizacje poza trasami pracy.",
        detail: "połów · receptury · ekwipunek", page: "activities", action: "Otwórz aktywności" },
      { key: "dailyContracts", category: "world", icon: "✓", title: "Zlecenia dnia", status: "Cele odnawiane codziennie",
        text: "Łącz pracę, handel, farmę i aktywności w krótkie cele. Odbieraj nagrody po potwierdzonym wykonaniu.",
        detail: dailyContractRows.length + " celów w panelu · nagrody · serie", page: "dailyContracts", action: "Zobacz cele" },
      { key: "skills", category: "world", icon: "✦", title: "Umiejętności", status: "" + learnedSkills + " rozpoczętych ścieżek",
        text: "Postępy zapisują się osobno dla zawodów, aktywności i służb. Wybrane poziomy zmieniają działanie systemów.",
        detail: skillCount + " specjalizacji w katalogu", page: "skills", action: "Rozwijaj postać" },
      { key: "cityProjects", category: "world", icon: "⌂", title: "Projekty miasta", status: "Wspólny cel społeczności",
        text: "Zbiory, dostawy, prace, usługi i wydarzenia dokładają wkład do celów całego miasta.",
        detail: cityProjectRows.length + " wspólnych celów · wkład osobisty · nagroda", page: "cityProjects", action: "Sprawdź projekty" },
      { key: "playerEvents", category: "community", icon: "★", title: "Wydarzenia graczy", status: "Twórz własne spotkania",
        text: "Organizuj quizy, wyścigi, derby, konwoje i spotkania. Zapis wyników i nagród jest częścią rozgrywki.",
        detail: playerEvents.length + " wydarzeń w tablicy · udział · organizacja", page: "playerEvents", action: "Dołącz do wydarzeń" },
      { key: "interactions", category: "community", icon: "◉", title: "Interakcje RP", status: "Rozgrywka blisko innych",
        text: "Rozmawiaj lokalnie, odgrywaj czynności i buduj relacje w mieście bez używania panelu komend.",
        detail: "rozmowy · gesty · wspólne historie", page: "interactions", action: "Otwórz interakcje" },
    ];
    grid.innerHTML = routes.filter(function (route) {
      return activityHubFilter === "all" || route.category === activityHubFilter;
    }).map(function (route) {
      var active = (route.key === "jobs" && !!player.job) || (route.key === "factions" && !!player.faction && !!player.onDuty);
      return '<article class="activity-hub-card" data-hub-category="' + route.category + '"><div class="activity-hub-card-top"><span class="activity-hub-icon">' + route.icon +
        '</span><span class="activity-hub-badge' + (active ? " is-active" : "") + '">' + (active ? "Aktywne" : esc(route.status)) + '</span></div><h3>' + esc(route.title) +
        '</h3><p>' + esc(route.text) + '</p><div class="job-meta"><span>' + esc(route.detail) + '</span></div><button class="secondary" onclick="navigate(\'' + route.page + '\')">' +
        esc(route.action) + ' <span aria-hidden="true">→</span></button></article>';
    }).join("");
    document.querySelectorAll("[data-hub-filter]").forEach(function (button) {
      button.classList.toggle("active", button.dataset.hubFilter === activityHubFilter);
    });
  }
  window.setActivityHubFilter = function (filter) {
    activityHubFilter = ["all", "work", "world", "community"].indexOf(filter) >= 0 ? filter : "all";
    renderActivityHub();
  };
  window.updateProfile = function (data) {
    data = data || {};
    if (data) {
      if (!player) player = data;
      else Object.keys(data).forEach(function (key) { player[key] = data[key]; });
    }
    if (!player) return;
    if (data.serverName) window.setServerName(data.serverName);
    if (data.ui || data.accountSettings) window.applyServerUi(player.ui, player.accountSettings);
    if (data.controls) window.applyControls(player.controls);
    if (data.themeColors) applyThemeColors(data.themeColors);
    if (Array.isArray(data.jobCatalog)) jobs = data.jobCatalog.map(function (job) {
      return [job.key, job.label, Number(job.level) || 1, Number(job.pay) || 0, job.description || "", job.cooperative === true,
        job.workMode === true, Number(job.tasksPerShift) || 0, job.start || null, job.requiredFaction || "", job.businessShiftType || ""];
    });
    var quickJobsDescription = document.querySelector("#page-overview .quick-grid button[onclick*=\"navigate('jobs')\"] small");
    if (quickJobsDescription && jobs.length) quickJobsDescription.textContent = jobs.length + " zawody i różne style pracy";
    jobSkills = Array.isArray(player.jobSkills) ? player.jobSkills : jobSkills;
    if (data.skillCatalog) skillCatalog = data.skillCatalog;
    skillProgress = player.skillProgress || {};
    if (Array.isArray(data.shopItems)) items = data.shopItems.map(function (item) {
      return [item.key, item.label, cash(item.price), item.description || ""];
    });
    if (Array.isArray(data.clothingCatalog)) clothes = data.clothingCatalog.map(function (outfit) {
      return [Number(outfit.model), outfit.label, cash(outfit.price)];
    });
    if (data.factionCatalog) factions = data.factionCatalog;
    var vehiclePriceLabel = data.vehiclePriceCents != null ? document.querySelector("#page-vehicles .purchase-panel small") : null;
    var licensePriceLabel = data.licenseFeeCents != null ? document.querySelector("#page-licenses .license-info p") : null;
    if (vehiclePriceLabel) vehiclePriceLabel.textContent = "Wymagane prawo jazdy B · " + cash(player.vehiclePriceCents);
    if (licensePriceLabel) licensePriceLabel.textContent = "Samochody osobowe · opłata egzaminacyjna " + cash(player.licenseFeeCents);
    var upgradeInput = document.getElementById("upgrade-id");
    if (upgradeInput && data.defaultUpgradeId) upgradeInput.value = data.defaultUpgradeId;
    world.bankCents = Number(player.bankCents) || 0;
    world.properties = player.properties || world.properties || {};
    var amount = cash(player.moneyCents),
      rank = Number(player.adminRank) || 0;
    document.getElementById("username-label").textContent =
      player.username || "—";
    document.getElementById("welcome-name").textContent =
      "Witaj, " + (player.username || "graczu") + ".";
    document.getElementById("money-label").textContent = amount;
    document.getElementById("overview-money").textContent = amount;
    document.getElementById("level-label").textContent = player.level || 1;
    document.getElementById("exp-label").textContent =
      (player.experience || 0) + " XP";
    document.getElementById("vehicle-count").textContent = (
      player.vehicles || []
    ).length;
    document.getElementById("faction-label").textContent =
      factions[player.faction] || "Cywil";
    var lic = !!(player.licenses && player.licenses.B);
    document.getElementById("license-label").textContent = lic
      ? "Posiadane"
      : "Brak";
    document.getElementById("license-status").textContent = lic
      ? "Posiadane"
      : "Nieposiadane";
    document.getElementById("license-status").classList.toggle("ok", lic);
    document.getElementById("license-button").disabled = lic;
    document.getElementById("license-button").textContent = lic
      ? "Prawo jazdy uzyskane"
      : "Rozpocznij egzamin";
    window.needsUpdated(
      player.needs && player.needs.hunger,
      player.needs && player.needs.thirst,
    );
    document.getElementById("stop-job").classList.toggle("hidden", !player.job);
    var activeJobStatus = document.getElementById("active-job-status");
    if (activeJobStatus) {
      var workProgress = player.jobWorkProgress;
      activeJobStatus.classList.toggle("hidden", !workProgress);
      if (workProgress) {
        var done = Math.max(0, Number(workProgress.done) || 0);
        var total = Math.max(1, Number(workProgress.total) || 1);
        var airportTask = workProgress.airportTask;
        var warehouseTask = workProgress.warehouseTask;
        var airportPanel = player.job === "airport_ground"
          ? (airportTask && Array.isArray(airportTask.options)
            ? '<article class="help-card airport-ground-task"><div class="eyebrow">LISTA KONTROLNA LOTNISKA</div><p>' + esc(airportTask.prompt || "Sprawdz instrukcje operacyjne.") + '</p><div class="job-meta">' + airportTask.options.map(function (option, index) {
              return '<button class="secondary" onclick="submitAirportGroundTask(' + (index + 1) + ',' + Number(airportTask.challengeId) + ')">' + esc(option) + '</button>';
            }).join("") + '</div></article>'
            : '<p class="muted">Podejdz do niebieskiego stanowiska operacyjnego lotniska, aby pobrac kolejna liste kontrolna.</p>')
          : '';
        var warehousePanel = player.job === "cargo_sorter"
          ? (warehouseTask && Array.isArray(warehouseTask.options)
            ? '<article class="help-card airport-ground-task"><div class="eyebrow">SORTOWANIE MANIFESTU</div><p>' + esc(warehouseTask.prompt || "Sprawdz etykiete ladunku.") + '</p><div class="job-meta">' + warehouseTask.options.map(function (option, index) {
              return '<button class="secondary" onclick="submitWarehouseSortingTask(' + (index + 1) + ',' + Number(warehouseTask.challengeId) + ')">' + esc(option) + '</button>';
            }).join("") + '</div></article>'
            : '<p class="muted">Podejdz do stanowiska sortowania w magazynie, aby zeskanowac nastepny ladunek.</p>')
          : '';
        activeJobStatus.innerHTML = '<strong>Zmiana: ' + esc(workProgress.label || "Praca") + '</strong><span>' + done + ' / ' + total +
          ' zadan do wyplaty</span><div class="achievement-progress"><span style="width:' + Math.min(100, Math.floor(done * 100 / total)) + '%"></span></div>' + airportPanel + warehousePanel;
      } else activeJobStatus.textContent = "";
    }
    document.getElementById("admin-nav").classList.toggle("hidden", rank < 1);
    document.getElementById("runtime-metrics-panel").classList.toggle("hidden", rank < 2);
    document.getElementById("admin-faction-manager").classList.toggle("hidden", rank < 2);
    document.getElementById("admin-rank").textContent = rank
      ? ["", "Moderator", "Administrator", "Właściciel"][rank]
      : "";
    if (rank < 1 && !document.getElementById("admin-panel").classList.contains("hidden")) {
      window.showDashboardView("overview");
    }
    renderVisibleProfileViews();
    document.getElementById("bank-balance").textContent = cash(world.bankCents);
  };
  window.updateSocial = function (data) {
    var previousOrganizationId = world.organization && Number(world.organization.id);
    world = data || world;
    var nextOrganizationId = world.organization && Number(world.organization.id);
    if (previousOrganizationId !== nextOrganizationId) {
      organizationMessages = [];
      organizationTreasury = { balanceCents: 0, transactions: [], canWithdraw: false };
      organizationRoster = { members: [], canManage: false };
      organizationFleet = { vehicles: [], availableVehicles: [], canManage: false };
    }
    organizationChatSettings = world.organizationChatSettings || organizationChatSettings;
    if (player) player.bankCents = Number(world.bankCents) || 0;
    renderVisibleProfileViews();
    document.getElementById("bank-balance").textContent = cash(world.bankCents);
  };
  window.updateMarket = function (listings) {
    marketListings = Array.isArray(listings) ? listings : [];
    renderMarket();
  };
  window.updateFuel = function (fuel, capacity, pricePerLiter) {
    document.getElementById("fuel-status").textContent =
      Number(fuel || 0).toFixed(1) + " / " + Number(capacity || 0).toFixed(0) + " l";
    document.getElementById("fuel-price").textContent =
      "Cena: " + cash(pricePerLiter) + "/l • płatność gotówką";
  };
  window.submitAirportGroundTask = function (choice, challengeId) {
    send("performAirportGroundTask", String(Number(challengeId) || 0) + ":" + String(Number(choice) || 0));
  };
  window.submitWarehouseSortingTask = function (choice, challengeId) {
    send("performWarehouseSortingTask", String(Number(challengeId) || 0) + ":" + String(Number(choice) || 0));
  };
  function renderJobs() {
    document.getElementById("jobs-list").innerHTML = jobs
      .map(function (j) {
        var factionLocked = !!j[9] && (String(player.faction || "") !== j[9] || !player.onDuty);
        var businessShiftLabels = { shop: "sklepie", fuel_station: "stacji paliw", workshop: "warsztacie", service: "biurze lub warsztacie" };
        var businessShiftNote = j[10] ? '<p class="muted">Wymaga aktywnej zmiany w ' + esc(businessShiftLabels[j[10]] || "firmie") + '.</p>' : '';
        var locked = Number(player.level) < j[2] || factionLocked;
        return (
          '<article class="job-card"><h3>' +
          esc(j[1]) +
          (j[5] ? ' <span class="eyebrow">EKIPA / 2 OSOBY</span>' : '') +
          (j[6] ? ' <span class="eyebrow">PRACA ZADANIOWA</span>' : '') +
          "</h3><p>" +
          esc(j[4]) +
          '</p>' + businessShiftNote + '<div class="job-meta"><span>Poziom ' +
          j[2] +
          "</span><span>" +
          j[3] +
          ',00 zł / trasa</span></div><button class="' +
          (locked ? "secondary" : "primary") +
          '" ' +
          (locked ? "disabled" : "") +
          ' onclick="send(&quot;startJob&quot;,&quot;' +
          j[0] +
          '&quot;)">' +
          (locked ? (factionLocked ? "Wymaga sluzby" : "Niedost\u0119pna") : j[5] ? "Do\u0142\u0105cz / stw\u00f3rz ekip\u0119" : (j[6] ? "Rozpocznij zmiane" : "Rozpocznij przy punkcie")) +
          "</button>" + (Array.isArray(j[8]) ? '<button class="secondary" onclick="send(&quot;setJobWaypoint&quot;,&quot;' + j[0] + '&quot;)">Poka\u017c punkt</button>' : '') + "</article>"
        ).replace(" / trasa</span>", j[6] ? " / zmiana (" + j[7] + " zadan)</span>" : " / trasa</span>");
      })
      .join("");
    renderJobRecords();
  }
  function renderJobRecords() {
    var labels = {}, workModes = {};
    jobs.forEach(function (job) { labels[job[0]] = job[1]; workModes[job[0]] = job[6] === true; });
    var skillsNode = document.getElementById("job-skills-list");
    var runsNode = document.getElementById("job-runs-list");
    var competitionNode = document.getElementById("job-competition-list");
    var competitionPeriod = document.getElementById("job-competition-period");
    var rewardMap = Object.create(null);
    jobCompetitionRewards.forEach(function (reward) { rewardMap[reward.job_key] = reward; });
    if (competitionPeriod) competitionPeriod.textContent = jobCompetitionEndsAt
      ? "Aktualny okres konczy sie: " + jobCompetitionEndsAt.replace("T", " ") + ". Top 10 kazdej pracy dostaje premie 2-15% do wyplat przez nastepne dwa tygodnie."
      : "Wyniki sa liczone osobno dla kazdej pracy. Top 10 otrzymuje premie do wyplat w kolejnym okresie.";
    if (competitionNode) {
      var grouped = Object.create(null);
      jobCompetition.forEach(function (row) {
        var key = String(row.job_key || "");
        grouped[key] = grouped[key] || [];
        if (grouped[key].length < 10) grouped[key].push(row);
      });
      var keys = Object.keys(grouped);
      competitionNode.innerHTML = keys.length ? keys.map(function (key) {
        var reward = rewardMap[key];
        var entries = grouped[key].map(function (row, index) {
          var badge = index === 0 ? "1." : index === 1 ? "2." : index === 2 ? "3." : (index + 1) + ".";
          return '<div class="job-meta"><span>' + badge + ' ' + esc(row.username || "Gracz") + '</span><span>' + cash(Number(row.score_cents || 0)) + '</span></div>';
        }).join("");
        return '<article class="job-card"><h3>' + esc(labels[key] || key) + '</h3>' +
          (reward ? '<p class="muted">Twoja premia w tym okresie: <strong>+' + Number(reward.bonus_percent || 0) + '%</strong> (miejsce ' + Number(reward.rank_position || 0) + ' poprzednio)</p>' : '') + entries + '</article>';
      }).join("") : '<article class="help-card"><p>Ranking rozpocznie sie po ukonczeniu pierwszych tras w tym okresie.</p></article>';
    }
    if (skillsNode) skillsNode.innerHTML = jobSkills.length
      ? jobSkills.map(function (skill) {
          return '<article class="job-card"><h3>' + esc(labels[skill.job_key] || skill.job_key) +
            '</h3><p>Poziom specjalizacji: <strong>' + Number(skill.job_level || 1) +
            '</strong></p><div class="job-meta"><span>' + Number(skill.job_experience || 0) + ' XP zawodowego</span><span>' +
            Number(skill.completed_runs || 0) + ' ukończonych tras</span></div><p class="muted">Zarobiono: ' + cash(Math.round(Number(skill.total_earned || 0) * 100)) + '</p></article>';
        }).join("")
      : '<article class="help-card"><p>Ukończ trasę, aby rozpocząć rozwój specjalizacji.</p></article>';
    if (runsNode) runsNode.innerHTML = jobRuns.length
      ? jobRuns.map(function (run) {
          var state = run.status === "completed" ? "Ukończona" : run.status === "cancelled" ? "Przerwana" : "Porzucona";
          var duration = Number(run.duration_seconds || 0);
          var elapsed = Math.floor(duration / 60) + " min " + (duration % 60) + " s";
          return '<article class="job-card"><h3>' + esc(labels[run.job_key] || run.job_key) +
            ' · ' + state + '</h3><div class="job-meta"><span>' + Number(run.checkpoints_completed || 0) +
            ' punktów trasy</span><span>' + elapsed + '</span></div><p class="muted">Nagroda: ' + cash(Math.round(Number(run.reward || 0) * 100)) +
            ' · ' + esc(run.finished_at || "") + '</p></article>';
        }).join("")
      : '<article class="help-card"><p>Historia tras pojawi się po pierwszej pracy.</p></article>';
    renderSkills();
  }
  function renderSkills() {
    var jobNode = document.getElementById("skill-job-list");
    var factionNode = document.getElementById("skill-faction-list");
    var activityNode = document.getElementById("skill-activity-list");
    if (!jobNode || !factionNode || !activityNode) return;
    var perLevel = Math.max(1, Number(player && player.skillExperiencePerLevel) || 250);
    var maximum = Math.max(1, Number(player && player.skillMaximumLevel) || 50);
    function card(label, description, level, xp, actions, category, experiencePerLevel) {
      level = Math.min(maximum, Math.max(1, Number(level) || 1));
      xp = Math.max(0, Number(xp) || 0);
      var threshold = Math.max(1, Number(experiencePerLevel) || perLevel);
      var percent = level >= maximum ? 100 : Math.floor((xp % threshold) / threshold * 100);
      return '<article class="job-card">' + (category ? '<div class="eyebrow">' + esc(category) + '</div>' : '') +
        '<h3>' + esc(label) + '</h3><p>' + esc(description || "") +
        '</p><div class="job-meta"><span>Poziom ' + level + ' / ' + maximum + '</span><span>' +
        Number(actions || 0) + ' działań</span></div><div class="achievement-progress"><span style="width:' + percent +
        '%"></span></div><small class="muted">' + (level >= maximum ? 'Poziom maksymalny' : (xp % threshold) + ' / ' + threshold + ' XP do kolejnego poziomu') + '</small></article>';
    }
    var jobRows = {};
    jobSkills.forEach(function (entry) { jobRows[entry.job_key] = entry; });
    jobNode.innerHTML = jobs.length ? jobs.map(function (job) {
      var data = jobRows[job[0]] || {};
      return card(job[1], job[4], data.job_level || 1, data.job_experience || 0, data.completed_runs || 0, "", player && player.jobExperiencePerLevel);
    }).join("") : '<article class="help-card"><p>Brak dostępnych specjalizacji zawodowych.</p></article>';
    var factionCards = [], activityCards = [];
    Object.keys(skillCatalog).sort().forEach(function (key) {
      var definition = skillCatalog[key];
      if (!definition || !definition.domain) return;
      var data = skillProgress[key] || {};
      var html = card(definition.label || key, definition.description, data.level || 1, data.experience || 0, data.actions || 0, definition.category);
      (definition.domain === "faction" ? factionCards : activityCards).push(html);
    });
    factionNode.innerHTML = factionCards.length ? factionCards.join("") : '<article class="help-card"><p>Brak specjalizacji frakcyjnych.</p></article>';
    activityNode.innerHTML = activityCards.length ? activityCards.join("") : '<article class="help-card"><p>Brak specjalizacji aktywności.</p></article>';
  }
  window.updateJobRecords = function (skills, runs, competition, rewards, periodEndsAt) {
    jobSkills = Array.isArray(skills) ? skills : [];
    jobRuns = Array.isArray(runs) ? runs : [];
    jobCompetition = Array.isArray(competition) ? competition : [];
    jobCompetitionRewards = Array.isArray(rewards) ? rewards : [];
    jobCompetitionEndsAt = String(periodEndsAt || "");
    renderJobRecords();
  };
  window.updateSkillProgress = function (key, progress) {
    if (!key) return;
    skillProgress[key] = progress || {};
    if (player) {
      player.skillProgress = player.skillProgress || {};
      player.skillProgress[key] = skillProgress[key];
    }
    renderSkills();
    if (isPageVisible("activityHub")) renderActivityHub();
  };
  function renderItems() {
    var inventory = (player && player.inventory) || {},
      entries = Object.entries(inventory).filter(function (e) {
        return Number(e[1]) > 0;
      });
    var labels = {
      water: "Woda",
      sandwich: "Kanapka",
      medkit: "Apteczka",
      repairkit: "Zestaw naprawczy",
      phone: "Smartfon",
      fertilizer: "Nawóz",
      farm_manure: "Obornik",
      farm_compost: "Kompost",
      tomato: "Pomidory",
      potato: "Ziemniaki",
      strawberry: "Truskawki",
      pumpkin: "Dynia",
      farm_tomato_juice: "Sok pomidorowy",
      farm_bread: "Chleb z farmy",
      farm_apple: "Jablka",
      farm_orange: "Pomarancze",
      farm_apple_juice: "Sok jablkowy",
      farm_orange_juice: "Sok pomaranczowy",
      farm_apple_pie: "Szarlotka",
      farm_orange_jam: "Konfitura pomaranczowa",
      farm_strawberry_juice: "Sok truskawkowy",
      farm_potato_crisps: "Chipsy ziemniaczane",
      farm_pumpkin_pie: "Ciasto dyniowe",
      farm_cheesecake: "Sernik",
      farm_cake: "Ciasto z maslem",
      farm_bacon: "Boczek",
      fish_stew: "Zupa rybna",
      seed_wheat: "Nasiona pszenicy",
      seed_corn: "Nasiona kukurydzy",
      seed_tomato: "Nasiona pomidorów",
      wheat: "Pszenica",
      corn: "Kukurydza",
      tomato: "Pomidory",
      fishing_rod: "Wędka",
      fish: "Ryba",
      rare_fish: "Rzadka ryba",
      drewno: "Drewno",
      ruda: "Ruda",
    };
    var foodEffects = {
      tomato: "glod +7, pragnienie +3", potato: "glod +9", strawberry: "glod +6, pragnienie +5", pumpkin: "glod +8",
      farm_tomato_juice: "glod +4, pragnienie +22", farm_bread: "glod +24", farm_apple: "glod +7, pragnienie +4",
      farm_orange: "glod +6, pragnienie +6", farm_apple_juice: "glod +4, pragnienie +22",
      farm_orange_juice: "glod +4, pragnienie +25", farm_apple_pie: "glod +32", farm_orange_jam: "glod +18",
      farm_strawberry_juice: "glod +4, pragnienie +24", farm_potato_crisps: "glod +16", farm_pumpkin_pie: "glod +34",
      farm_cheesecake: "glod +36", farm_cake: "glod +38", farm_bacon: "glod +15", fish_stew: "glod +32",
    };
    document.getElementById("inventory-list").innerHTML = entries.length
      ? entries
          .map(function (e) {
            var use = ["water", "sandwich", "medkit", "repairkit", "tomato", "potato", "strawberry", "pumpkin",
              "farm_tomato_juice", "farm_bread", "farm_apple", "farm_orange", "farm_apple_juice", "farm_orange_juice",
              "farm_apple_pie", "farm_orange_jam", "farm_strawberry_juice", "farm_potato_crisps", "farm_pumpkin_pie",
              "farm_cheesecake", "farm_cake", "farm_bacon", "fish_stew"].indexOf(e[0]) !== -1;
            return (
              '<div class="item-row"><div><strong>' +
              esc(labels[e[0]] || e[0]) +
              "</strong><small>Ilość: " +
              Number(e[1]) +
              (foodEffects[e[0]] ? " - " + foodEffects[e[0]] : "") +
              "</small></div>" +
              (e[0] === "phone"
                ? '<button class="secondary" onclick="navigate(&quot;phone&quot;)">Otwórz</button>'
                : use
                ? '<button class="secondary" onclick="send(&quot;useItem&quot;,&quot;' +
                  esc(e[0]) +
                  '&quot;)">Użyj</button>'
                : "") +
              "</div>"
            );
          })
          .join("")
      : '<div class="item-row"><div><strong>Ekwipunek jest pusty</strong><small>Odwiedź sklep lub wykonaj pracę.</small></div></div>';
  }
  function renderVehicles() {
    var v = (player && player.vehicles) || [];
    renderMarketSelector();
    document.getElementById("vehicles-list").innerHTML = v.length
      ? v
          .map(function (row) {
            return (
              '<div class="vehicle-row"><div><strong>' +
              esc(row.name || "Pojazd") +
              "</strong><small>Model " +
              Number(row.model) +
              " • numer " +
              Number(row.id) +
              '</small></div><button class="primary" ' +
              (row.marketListingId || row.organizationId ? "disabled" : "") +
              ' onclick="send(&quot;spawnVehicle&quot;,' +
              Number(row.id) +
              ')">' +
              (row.organizationId ? "Pojazd organizacji" : row.marketListingId ? "Wystawiony na giełdzie" : "Wyciągnij") +
              "</button></div>"
            );
          })
          .join("")
      : '<div class="vehicle-row"><div><strong>Brak prywatnych pojazdów</strong><small>Zdaj prawo jazdy B i kup auto.</small></div></div>';
  }
  window.updateVehicleServiceHistory = function (rows) {
    rows = Array.isArray(rows) ? rows : [];
    var target = document.getElementById("vehicle-service-history");
    if (!target) return;
    target.innerHTML = rows.length
      ? rows.map(function (order) {
          var status = order.status === "completed" ? "Zakończono" : order.status === "cancelled" ? "Anulowano" : "W toku";
          var itemLabels = { labor: "Robocizna", engine_parts: "Części silnika" };
          var lines = String(order.line_items || "").split(",").map(function (line) {
            var separator = line.indexOf(":");
            if (separator < 0) return "";
            var key = line.slice(0, separator);
            return esc(itemLabels[key] || key) + " " + cash(Number(line.slice(separator + 1)));
          }).filter(Boolean);
          return '<article class="help-card"><h3>' + esc(order.vehicle_name || "Pojazd") + ' · ' + esc(order.display_name || "Serwis") +
            '</h3><p>' + status + ' · silnik ' + Number(order.health_before) + ' → ' + Number(order.health_after) +
            ' · koszt ' + cash(Number(order.cost_cents)) + '</p><small>' + lines.join(" · ") + '</small><small>' + esc(order.created_at || "") + '</small></article>';
        }).join("")
      : '<article class="help-card"><p>Brak historii serwisowej. Każda naprawa zostawi tu rachunek.</p></article>';
  };
  function renderMarketSelector() {
    var select = document.getElementById("market-vehicle");
    if (!select) return;
    var vehicles = (player && player.vehicles) || [];
    select.innerHTML = vehicles.length
      ? vehicles
          .map(function (vehicle) {
            return (
              '<option value="' +
              Number(vehicle.id) +
              '" ' +
              (vehicle.marketListingId || vehicle.organizationId ? "disabled" : "") +
              ">" +
              esc(vehicle.name || "Pojazd") +
              " • ID " +
              Number(vehicle.id) +
              (vehicle.organizationId ? " • organizacyjny" : vehicle.marketListingId ? " • wystawiony" : "") +
              "</option>"
            );
          })
          .join("")
      : '<option value="">Brak pojazdów</option>';
  }
  function renderMarket() {
    var list = document.getElementById("market-list");
    if (!list) return;
    list.innerHTML = marketListings.length
      ? marketListings
          .map(function (listing) {
            return (
              '<article class="store-card"><div class="store-symbol orange">⇄</div><h3>' +
              esc(listing.name || "Pojazd") +
              '</h3><p>Model ' +
              Number(listing.model) +
              " • sprzedający: " +
              esc(listing.seller) +
              '</p><div class="job-meta"><span>' +
              cash(listing.priceCents) +
              '</span></div><div class="card-actions"><button class="secondary" onclick="send(&quot;previewMarketVehicle&quot;,' +
              Number(listing.model) +
              ')">Podgląd 3D</button><button class="primary" onclick="send(&quot;buyVehicleListing&quot;,' +
              Number(listing.id) +
              ')">Kup pojazd</button></div></article>'
            );
          })
          .join("")
      : '<div class="item-row"><strong>Brak aktualnych ogłoszeń na giełdzie.</strong></div>';
  }
  function renderFactions() {
    var dutyPanel = document.getElementById("faction-duty-panel");
    var operationsPanel = document.getElementById("faction-operations-panel");
    var isOperationalFaction = !!(player && (player.faction === "police" || player.faction === "ems"));
    var isOnDuty = !!(player && player.onDuty);
    if (operationsPanel) operationsPanel.classList.toggle("hidden", !isOperationalFaction || !isOnDuty);
    var fineControls = document.getElementById("police-fine-controls");
    if (fineControls) fineControls.classList.toggle("hidden", !player || player.faction !== "police");
    if (dutyPanel) {
      var hasFaction = !!(player && player.faction);
      dutyPanel.classList.toggle("hidden", !hasFaction);
      if (hasFaction) {
        document.getElementById("faction-duty-title").textContent = factions[player.faction] || player.faction;
        document.getElementById("faction-duty-status").textContent = player.onDuty ? "Na służbie" : "Poza służbą";
        document.getElementById("faction-duty-toggle").textContent = player.onDuty ? "Zakończ służbę" : "Rozpocznij służbę";
        document.getElementById("faction-duty-toggle").className = player.onDuty ? "danger" : "primary";
        document.getElementById("faction-radio-message").maxLength =
          Number(player.factionSettings && player.factionSettings.radioMessageMaxLength) || 180;
      }
    }
    var list = [
      ["police", "Porządek publiczny i interwencje."],
      ["fire", "Pożary i zabezpieczenie zdarzeń."],
      ["ems", "Pomoc medyczna i transport pacjentów."],
    ];
    document.getElementById("factions-list").innerHTML = list
      .map(function (f) {
        return (
          '<article class="job-card"><h3>' +
          factions[f[0]] +
          "</h3><p>" +
          f[1] +
          '</p><button class="primary" onclick="send(&quot;joinFaction&quot;,&quot;' +
          f[0] +
          '&quot;)">' +
          (player.faction === f[0] ? "Twoja frakcja" : "Złóż podanie") +
          "</button></article>"
        );
      })
      .join("");
    renderFireIncidents();
  }
  window.updateFactionTargets = function (rows) {
    var list = document.getElementById("faction-targets-list");
    if (!list) return;
    rows = Array.isArray(rows) ? rows : [];
    if (!rows.length) {
      list.innerHTML = '<div class="item-row"><strong>Brak zalogowanych osób w pobliżu.</strong></div>';
      return;
    }
    list.innerHTML = rows.map(function (target) {
      var id = Number(target.id) || 0;
      var buttons = [];
      if (player && player.faction === "police") {
        if (Number(target.wanted) > 0) {
          buttons.push('<button class="secondary" onclick="send(\'toggleTargetRestraint\',\'' + id + '\')">' +
            (target.restrained ? "Zdejmij kajdanki" : "Załóż kajdanki") + "</button>");
          if (target.restrained) buttons.push('<button class="primary" onclick="send(\'arrestWantedPlayer\',\'' + id + '\')">Aresztuj</button>');
        }
        buttons.push('<button class="secondary" onclick="issueFineFromUi(' + id + ')">Wystaw mandat</button>');
        if (target.towEligible) buttons.push('<button class="secondary" onclick="send(\'towFactionTarget\',\'' + id + '\')">Odholuj pojazd</button>');
      } else if (player && player.faction === "ems") {
        buttons.push('<button class="primary" onclick="send(\'treatFactionTarget\',\'' + id + '\')">Udziel pomocy</button>');
      }
      return '<article class="job-card"><div class="eyebrow">' + Number(target.distance || 0) + ' m · ' +
        (Number(target.wanted) > 0 ? Number(target.wanted) + ' GWIAZDEK' : 'BEZ POSZUKIWAŃ') +
        '</div><h3>' + esc(target.name || "Gracz") + '</h3><p>Zdrowie: ' + Number(target.health || 0) + '%' +
        (target.vehicleName ? ' · pojazd: ' + esc(target.vehicleName) : '') + '</p>' +
        '<div class="card-actions">' + buttons.join("") + '</div></article>';
    }).join("");
  };
  window.updateFactionServiceData = function (data) {
    var minutesLabel = document.getElementById("faction-service-minutes");
    var bonusCopy = document.getElementById("faction-service-bonus-copy");
    if (!minutesLabel || !bonusCopy) return;
    if (!data) {
      minutesLabel.textContent = "Brak aktywnej frakcji";
      bonusCopy.textContent = "Dołącz do frakcji, aby gromadzić czas służby.";
      return;
    }
    var minutes = Math.max(0, Number(data.minutes) || 0);
    var multiplier = Math.max(1, Number(data.multiplier) || 1);
    minutesLabel.textContent = minutes + " min służby w tym tygodniu";
    if (data.nextTier) {
      var remaining = Math.max(0, Number(data.nextTier.minutes) - minutes);
      bonusCopy.textContent = "Premia x" + multiplier.toFixed(2) + ". Do x" +
        Number(data.nextTier.multiplier).toFixed(2) + " brakuje " + remaining + " min.";
    } else {
      bonusCopy.textContent = "Premia x" + multiplier.toFixed(2) + ". Osiągnięto najwyższy próg na ten tydzień.";
    }
  };
  window.issueFineFromUi = function (targetId) {
    var amount = Math.round((Number(document.getElementById("police-fine-amount").value) || 0) * 100);
    var reason = document.getElementById("police-fine-reason").value.trim();
    if (amount < 1 || !reason) return;
    send("issuePoliceFine", String(targetId) + "|" + String(amount) + "|" + reason);
  };
  function renderFireIncidents() {
    var panel = document.getElementById("fire-incidents-panel");
    var list = document.getElementById("fire-incidents-list");
    if (!panel || !list) return;
    var isFirefighter = !!(player && player.faction === "fire");
    panel.classList.toggle("hidden", !isFirefighter);
    if (!isFirefighter) return;
    var onDuty = player.onDuty === true;
    document.getElementById("fire-duty-hint").textContent = onDuty
      ? "Wskaż trasę do zdarzenia i gaś ogniska na miejscu."
      : "Rozpocznij służbę w panelu powyżej, aby zobaczyć zgłoszenia.";
    list.innerHTML = fireIncidents.length
      ? fireIncidents.map(function (incident) {
          var actions = onDuty
            ? '<div class="admin-buttons"><button class="secondary" onclick="send(\'setFireWaypoint\',' + Number(incident.id) + ')">Wyznacz trasę</button>' +
              '<button class="primary" onclick="send(\'extinguishFireIncident\')">Gaś ognisko</button></div>'
            : "";
          return '<article class="job-card fire-incident-card"><div class="eyebrow">INTERWENCJA SAFD · #' +
            Number(incident.id) + '</div><h3>Pożar · ' + esc(incident.label) + '</h3><p>Pozostałe ogniska do ugaszenia: ' +
            Number(incident.remaining) + ' / ' + Number(incident.total) + '</p>' + actions + '</article>';
        }).join("")
      : '<article class="help-card"><p>' + (onDuty ? "Brak aktywnych pożarów. Zgłoszenia pojawią się tutaj automatycznie." : "Brak dostępnych zgłoszeń poza służbą.") + '</p></article>';
  }
  window.updateFireIncidents = function (rows) {
    fireIncidents = Array.isArray(rows) ? rows : [];
    renderFireIncidents();
  };
  window.updateParkingPanel = function (data) {
    parkingPanelData = data || null;
    var location = document.getElementById("parking-location");
    var status = document.getElementById("parking-ticket-status");
    var button = document.getElementById("parking-purchase-button");
    var inspection = document.getElementById("parking-inspection-panel");
    if (!parkingPanelData) return;
    location.textContent = parkingPanelData.nearMeter
      ? "Parkometr: " + (parkingPanelData.meterLabel || "miejska strefa parkingowa")
      : "Podejdź do parkometru, aby kupić bilet lub przeprowadzić kontrolę.";
    var seconds = Number(parkingPanelData.remainingSeconds) || 0;
    status.textContent = seconds > 0
      ? "Aktywny bilet" + (parkingPanelData.ticketMeterLabel ? " · " + parkingPanelData.ticketMeterLabel : "") + " · pozostało " + Math.ceil(seconds / 60) + " min."
      : (parkingPanelData.hasVehicle ? "Ten pojazd nie ma aktywnego biletu parkingowego." : "Wsiądź za kierownicę własnego pojazdu, aby sprawdzić bilet.");
    button.disabled = !parkingPanelData.canPurchase;
    button.title = parkingPanelData.canPurchase ? "" : "Podjedź własnym pojazdem i zatrzymaj się przy parkometrze.";
    inspection.classList.toggle("hidden", !parkingPanelData.isPolice);
    var select = document.getElementById("parking-minutes");
    var maximum = Number(parkingPanelData.maximumMinutes) || 240;
    var previous = Number(select.value) || 60;
    var options = [15, 30, 60, 120, 240].filter(function (minutes) { return minutes <= maximum; });
    if (options.indexOf(maximum) === -1 && maximum > 0) options.push(maximum);
    options.sort(function (a, b) { return a - b; });
    select.innerHTML = options.map(function (minutes) {
      var label = minutes >= 60 && minutes % 60 === 0 ? (minutes / 60) + (minutes === 60 ? " godzina" : " godziny") : minutes + " minut";
      return '<option value="' + minutes + '">' + label + '</option>';
    }).join("");
    select.value = String(options.indexOf(previous) !== -1 ? previous : options[options.length - 1]);
    updateParkingPricePreview();
  };
  function updateParkingPricePreview() {
    var select = document.getElementById("parking-minutes");
    var preview = document.getElementById("parking-price-preview");
    if (!select || !preview) return;
    var rate = Number(parkingPanelData && parkingPanelData.pricePerMinuteCents) || 0;
    preview.textContent = "Opłata: " + cash(Number(select.value) * rate) + " · płatność gotówką";
  }
  window.purchaseParkingTicket = function () {
    var minutes = Number(document.getElementById("parking-minutes").value);
    send("purchaseParkingTicket", minutes);
  };
  window.setParkingInspectionResult = function (success, message) {
    var result = document.getElementById("parking-inspection-result");
    result.textContent = String(message || "");
    result.classList.toggle("ok", success === true);
  };
  document.getElementById("parking-minutes").addEventListener("change", updateParkingPricePreview);
  function renderProperties() {
    var list = document.getElementById("properties-list");
    if (!list) return;
    var properties = world.propertyCatalog || [];
    var rentalSettings = propertyRentalSettings;
    var labels = rentalSettings.ui || {};
    list.innerHTML = properties.length
      ? properties
          .map(function (property) {
            var owned = !!(world.properties && world.properties[property.key]);
            var status = (world.propertyStatus && world.propertyStatus[property.key]) || {};
            var rentCents = Number(status.rentPriceCents || property.rentPriceCents) || 0;
            var controls = "";
            var details = "<p>" + esc(labels.priceLabel || "Cena zakupu") + ": " + cash(property.price) + "</p>";
            if (status.ownerName) {
              details += "<p>" + esc((labels.ownerLabel || "Właściciel: {owner}").replace("{owner}", status.ownerName)) + "</p>";
            }
            if (status.isSpawnPoint) {
              details += '<p class="property-rental-note">Tutaj pojawisz się po następnym zalogowaniu.</p>';
            }

            if (rentalSettings.enabled && rentCents > 0 && status.isOwner) {
              details += '<p class="property-rental-note">' + esc(labels.landlordHint || "") + "</p>";
              if (status.rented) {
                details += "<p>" + esc((labels.occupiedStatus || "Wynajęta graczowi: {tenant}").replace("{tenant}", status.tenantName || "—")) + "</p>";
              } else {
                details += "<p>" + esc(status.listingOpen ? (labels.availableStatus || "Wolna oferta najmu") : (labels.closedStatus || "Właściciel nie wynajmuje tego lokalu")) + "</p>";
                controls += '<div class="property-rent-controls"><label for="rent-price-' + esc(property.key) + '">' +
                  esc(labels.rentPriceLabel || "Czynsz tygodniowy") + '</label><input id="rent-price-' + esc(property.key) +
                  '" type="number" min="' + (Number(rentalSettings.minimumWeeklyRentCents) / 100 || 0.01) + '" max="' +
                  (Number(rentalSettings.maximumWeeklyRentCents) / 100 || 2500) + '" step="0.01" value="' + (rentCents / 100).toFixed(2) + '"><button class="secondary" onclick="savePropertyRentPrice(&quot;' +
                  esc(property.key) + '&quot;)">' + esc(labels.savePriceButton || "Zapisz cenę najmu") + "</button></div>";
                controls += '<button class="' + (status.listingOpen ? "secondary" : "primary") + '" onclick="send(&quot;togglePropertyRental&quot;,&quot;' +
                  esc(property.key) + '&quot;)">' + esc(status.listingOpen ? (labels.toggleClosedButton || "Wycofaj ofertę") : (labels.toggleOpenButton || "Wystaw w najmie")) + "</button>";
              }
            } else if (rentalSettings.enabled && rentCents > 0 && status.isTenant) {
              details += '<p class="property-rental-note">' + esc(labels.tenantHint || "") + "</p>";
              var expiry = status.expiresAt ? new Date(Number(status.expiresAt) * 1000).toLocaleString("pl-PL") : "—";
              details += "<p>" + esc((labels.tenantUntil || "Najem do: {date}").replace("{date}", expiry)) + "</p>";
              controls += '<button class="primary" onclick="send(&quot;rentProperty&quot;,&quot;' + esc(property.key) + '&quot;)">' +
                esc((labels.renewButton || "Przedłuż najem o {days} dni · {price}").replace("{days}", String(rentalSettings.termDays || 7)).replace("{price}", cash(rentCents))) + "</button>";
              controls += '<button class="secondary" onclick="send(&quot;endPropertyRental&quot;,&quot;' + esc(property.key) + '&quot;)">' + esc(labels.cancelButton || "Zakończ najem") + "</button>";
            } else if (rentalSettings.enabled && rentCents > 0 && status.rented) {
              details += "<p>" + esc((labels.occupiedStatus || "Wynajęta graczowi: {tenant}").replace("{tenant}", status.tenantName || "—")) + "</p>";
            } else if (rentalSettings.enabled && rentCents > 0 && status.listingOpen && status.ownerName) {
              details += "<p>" + esc(labels.availableStatus || "Wolna oferta najmu") + "</p>";
              controls += '<button class="primary" onclick="send(&quot;rentProperty&quot;,&quot;' + esc(property.key) + '&quot;)">' +
                esc((labels.rentButton || "Najmij na {days} dni · {price}/tydzień").replace("{days}", String(rentalSettings.termDays || 7)).replace("{price}", cash(rentCents))) + "</button>";
            } else if (status.ownerName) {
              details += "<p>" + esc(labels.closedStatus || "Właściciel nie wynajmuje tego lokalu") + "</p>";
            }

            if (!status.ownerName && !owned) {
              controls += '<button class="primary" onclick="send(&quot;buyProperty&quot;,&quot;' + esc(property.key) + '&quot;)">' +
                esc(labels.buyButton || "Kup przy wejściu") + "</button>";
            } else if (owned) {
              controls = '<span class="pill">' + esc(labels.ownedButton || "Twoja nieruchomość") + "</span>" + controls;
              controls += '<button class="' + (status.isSpawnPoint ? "secondary" : "primary") + '" onclick="send(&quot;togglePropertySpawn&quot;,&quot;' +
                esc(property.key) + '&quot;)">' + esc(status.isSpawnPoint ? "Przywróć spawn miejski" : "Ustaw miejsce spawnu tutaj") + "</button>";
            }
            return '<article class="store-card"><div class="store-symbol blue">⌂</div><h3>' + esc(property.name) + "</h3>" + details + controls + "</article>";
          })
          .join("")
      : '<div class="item-row"><strong>Brak dostępnych nieruchomości.</strong></div>';
    renderPropertyAccessManager();
  }
  function renderPropertyAccessManager() {
    var panel = document.getElementById("property-access-panel");
    var select = document.getElementById("property-access-property");
    var list = document.getElementById("property-access-list");
    var historyList = document.getElementById("property-access-history");
    if (!panel || !select || !list || !historyList) return;
    var owned = (world.propertyCatalog || []).filter(function (property) {
      var status = (world.propertyStatus || {})[property.key] || {};
      return status.isOwner === true;
    });
    panel.classList.toggle("hidden", owned.length === 0);
    if (!owned.length) {
      select.innerHTML = "";
      list.innerHTML = "";
      historyList.innerHTML = "";
      return;
    }
    var previous = select.value;
    select.innerHTML = owned.map(function (property) {
      return '<option value="' + esc(property.key) + '">' + esc(property.name) + '</option>';
    }).join("");
    if (owned.some(function (property) { return property.key === previous; })) select.value = previous;
    var selected = select.value;
    var status = (world.propertyStatus || {})[selected] || {};
    var grants = Array.isArray(status.accessGrants) ? status.accessGrants : [];
    list.innerHTML = grants.length ? grants.map(function (grant) {
      return '<article class="help-card"><h3>' + esc(grant.username || "Gracz") + '</h3><p>' +
        (grant.accessLevel === "resident" ? "Domownik · dostęp do schowka" : "Gość · wejście do nieruchomości") +
        '</p><button class="danger" onclick="revokePropertyAccess(' + Number(grant.accountId) + ')">Cofnij klucz</button></article>';
    }).join("") : '<article class="help-card"><p>Nie nadano jeszcze żadnych kluczy.</p></article>';
    var history = Array.isArray(status.accessHistory) ? status.accessHistory : [];
    var eventLabels = { granted: "Nadano klucz", updated: "Zmieniono poziom dostępu", revoked: "Cofnięto klucz" };
    historyList.innerHTML = history.length ? history.map(function (entry) {
      var access = entry.accessLevel === "resident" ? "Domownik" : entry.accessLevel === "guest" ? "Gość" : "";
      return '<article class="help-card"><p>' + esc(eventLabels[entry.eventType] || "Zmiana dostępu") + ' · ' +
        esc(entry.username || "Konto usunięte") + (access ? " · " + access : "") + '</p><small>' + esc(entry.createdAt || "") + '</small></article>';
    }).join("") : '<article class="help-card"><p>Historia zmian jest pusta.</p></article>';
    select.onchange = renderPropertyAccessManager;
  }
  window.grantPropertyAccess = function () {
    var propertyKey = document.getElementById("property-access-property").value;
    var username = document.getElementById("property-access-username").value.trim();
    var accessLevel = document.getElementById("property-access-level").value;
    if (!propertyKey || !username) return window.notify("Wpisz login gracza.", "error");
    send("grantPropertyAccess", propertyKey + "|" + username + "|" + accessLevel);
    document.getElementById("property-access-username").value = "";
  };
  window.revokePropertyAccess = function (accountId) {
    var propertyKey = document.getElementById("property-access-property").value;
    if (propertyKey && Number(accountId) > 0) send("revokePropertyAccess", propertyKey + "|" + Number(accountId));
  };
  function renderPropertyStorage(data) {
    var panel = document.getElementById("property-storage-panel");
    if (!panel) return;
    if (!data || !data.propertyKey) {
      propertyStorage = false;
      panel.classList.add("hidden");
      return;
    }
    propertyStorage = data;
    panel.classList.remove("hidden");
    document.getElementById("property-storage-title").textContent = data.propertyName || "Schowek nieruchomości";
    var entries = Array.isArray(data.items) ? data.items : [];
    var inventory = (player && player.inventory) || {};
    var blocked = Array.isArray(data.blockedItems) ? data.blockedItems : [];
    var stored = {};
    entries.forEach(function (entry) { stored[entry.name] = Number(entry.amount) || 0; });
    var usedSlots = entries.filter(function (entry) { return Number(entry.amount) > 0; }).length;
    document.getElementById("property-storage-capacity").textContent =
      "Zajęte miejsca: " + usedSlots + " / " + Number(data.maximumSlots || 0) +
      " · limit stosu: " + Number(data.maximumStack || 0);
    document.getElementById("property-storage-note").textContent = blocked.length
      ? "Schowek działa tylko we wnętrzu nieruchomości. Wyłączone przedmioty: " + blocked.join(", ") + "."
      : "Schowek działa tylko we wnętrzu nieruchomości.";
    document.getElementById("property-storage-list").innerHTML = entries.length
      ? entries.map(function (entry) {
          return '<div class="item-row"><strong>' + esc(entry.name) + '</strong><small>' +
            (Number(entry.amount) || 0) + ' szt.</small></div>';
        }).join("")
      : '<div class="item-row"><small>Schowek jest pusty.</small></div>';
    var names = Array.from(new Set(Object.keys(inventory).concat(Object.keys(stored))))
      .filter(function (name) {
        return Number(inventory[name] || 0) > 0 || Number(stored[name] || 0) > 0;
      }).sort();
    var select = document.getElementById("property-storage-item");
    select.innerHTML = names.length
      ? names.map(function (name) {
          var suffix = " · przy sobie: " + (Number(inventory[name]) || 0) + " · w schowku: " + (Number(stored[name]) || 0);
          return '<option value="' + esc(name) + '">' + esc(name + suffix) + '</option>';
        }).join("")
      : '<option value="">Brak dostępnych przedmiotów</option>';
    select.disabled = names.length === 0;
    document.getElementById("property-storage-amount").max = Number(data.maximumStack) || 1;
    panel.querySelectorAll(".property-storage-controls button").forEach(function (button) {
      button.disabled = names.length === 0;
    });
    var transactions = Array.isArray(data.transactions) ? data.transactions : [];
    document.getElementById("property-storage-history").innerHTML = transactions.length
      ? transactions.map(function (transaction) {
          var deposited = transaction.direction === "deposit";
          return '<article class="help-card"><p><strong>' + esc(transaction.username || "Gracz") + '</strong> ' +
            (deposited ? "odłożył" : "wyjął") + ' ' + Number(transaction.amount) + ' × ' + esc(transaction.item_name || "przedmiot") +
            '</p><small>' + esc(transaction.created_at || "") + '</small></article>';
        }).join("")
      : '<article class="help-card"><p>Brak zapisanych operacji schowka.</p></article>';
  }
  window.updatePropertyStorage = renderPropertyStorage;
  window.propertyStorageAction = function (direction) {
    if (!propertyStorage || (direction !== "deposit" && direction !== "withdraw")) return;
    var itemName = document.getElementById("property-storage-item").value;
    var amount = Math.floor(Number(document.getElementById("property-storage-amount").value) || 0);
    if (!itemName || amount < 1) {
      window.notify("Wybierz przedmiot i poprawną ilość.", "error");
      return;
    }
    send("propertyStorageTransfer", direction + "|" + propertyStorage.propertyKey + "|" + itemName + "|" + amount);
  };
  function renderOrganization() {
    var panel = document.getElementById("organization-panel");
    if (!panel) return;
    var organization = world.organization;
    var invitations = organizationInvites.map(function (invite) {
      return '<article class="help-card organization-invitation"><div><div class="eyebrow">ZAPROSZENIE</div><h3>' +
        esc(invite.organizationName) + '</h3><p>Zaprasza: ' + esc(invite.inviterName) + ' · ważne jeszcze ' +
        Math.ceil(Number(invite.expiresInSeconds) || 0) + ' s</p></div><div class="admin-buttons">' +
        '<button class="primary" onclick="send(\'respondOrganizationInvite\',\'accept\')">Dołącz</button>' +
        '<button class="secondary" onclick="send(\'respondOrganizationInvite\',\'decline\')">Odrzuć</button></div></article>';
    }).join("");
    var chatMessages = organizationMessages.map(function (message) {
      return '<article class="organization-chat-message"><header><strong>' + esc(message.sender) +
        '</strong><time>' + esc(message.time || "") + '</time></header><p>' + esc(message.message) + '</p></article>';
    }).join("");
    var treasuryTransactions = (organizationTreasury.transactions || []).map(function (transaction) {
      var deposit = transaction.type === "deposit";
      return '<article class="organization-treasury-entry"><div><strong>' + esc(transaction.actor) +
        '</strong><small>' + esc(transaction.time || "") + '</small></div><span class="' + (deposit ? "deposit" : "withdraw") + '">' +
        (deposit ? "Wpłata +" : "Wypłata −") + cash(transaction.amountCents) + '</span></article>';
    }).join("");
    var organizationMembers = (organizationRoster.members || []).map(function (member) {
      return '<article class="organization-member"><div><strong>' + esc(member.username) +
        '</strong><small>' + (member.rank === "leader" ? "Lider" : "Członek") +
        (member.joinedAt ? ' · od ' + esc(member.joinedAt) : '') + '</small></div>' +
        (organizationRoster.canManage && member.rank === "member"
          ? '<button class="danger" onclick="send(\'removeOrganizationMember\',' + Number(member.id) + ')">Usuń z organizacji</button>'
          : '') + '</article>';
    }).join("");
    var organizationFleetRows = (organizationFleet.vehicles || []).map(function (vehicle) {
      return '<article class="organization-fleet-vehicle"><div><strong>' + esc(vehicle.name) + '</strong><small>Model ' +
        Number(vehicle.model) + ' · właściciel: ' + esc(vehicle.ownerName) + ' · ' +
        (vehicle.isOut ? "pojazd na mieście" : "w garażu") + '</small></div><div class="organization-fleet-actions"><button class="primary" ' +
        (vehicle.isOut ? "disabled" : "") + ' onclick="send(\'spawnOrganizationVehicle\',' + Number(vehicle.id) + ')">' +
        (vehicle.isOut ? "Już wyciągnięty" : "Wyciągnij") + '</button>' +
        (organizationFleet.canManage && !vehicle.isOut ? '<button class="danger" onclick="send(\'removeOrganizationVehicle\',' + Number(vehicle.id) + ')">Usuń z floty</button>' : '') +
        '</div></article>';
    }).join("");
    var organizationFleetOptions = (organizationFleet.availableVehicles || []).map(function (vehicle) {
      return '<option value="' + Number(vehicle.id) + '">' + esc(vehicle.name) + ' · ID ' + Number(vehicle.id) + '</option>';
    }).join("");
    if (organization) {
      var inviteForm = organization.rank === "leader"
        ? '<section class="organization-invite-form"><h3>Zaproś gracza</h3><p class="muted">Zapraszaj graczy, którzy są teraz online.</p>' +
          '<div class="shop-control"><input id="organization-invite-name" maxlength="24" placeholder="Login gracza" autocomplete="off">' +
          '<button class="primary" onclick="inviteOrganizationMember()">Wyślij zaproszenie</button></div></section>'
        : "";
      panel.innerHTML = `
        <article class="help-card">
          <h3>${esc(organization.name)}</h3>
          <p>Ranga: ${organization.rank === "leader" ? "Lider" : "Członek"}</p>
          ${inviteForm}
          ${
            organization.rank === "leader"
              ? '<p class="muted">Jako lider zarządzasz zaproszeniami z tego panelu.</p>'
              : '<button class="danger" onclick="send(\'leaveOrganization\')">Opuść organizację</button>'
          }
        </article>`;
      panel.insertAdjacentHTML("beforeend", '<section class="help-card organization-roster"><div class="section-heading"><div><div class="eyebrow">CZŁONKOWIE</div><h3>Skład organizacji</h3><p class="muted">' +
        (organizationRoster.canManage ? "Lider może usuwać członków z tej listy." : "Lista członków Twojej organizacji.") +
        '</p></div><strong>' + (organizationRoster.members || []).length + '</strong></div><div class="organization-roster-list">' +
        (organizationMembers || '<p class="muted">Lista składu jest wczytywana.</p>') + '</div></section>');
      panel.insertAdjacentHTML("beforeend", '<section class="help-card organization-fleet"><div class="section-heading"><div><div class="eyebrow">GARAŻ ORGANIZACJI</div><h3>Wspólna flota</h3><p class="muted">Pojazdy wyciągniesz i odstawisz przy garażu. Nieaktywne auta wracają do garażu po 3 minutach.</p></div></div>' +
        (organizationFleet.canManage ? '<div class="organization-fleet-assign"><select id="organization-fleet-vehicle" aria-label="Własny pojazd do dodania"><option value="">Wybierz swój pojazd</option>' +
          organizationFleetOptions + '</select><button class="secondary" onclick="assignOrganizationVehicle()">Dodaj do floty</button></div>' : '') +
        '<div class="organization-fleet-list">' + (organizationFleetRows || '<p class="muted">Flota organizacji jest pusta.</p>') + '</div></section>');
      panel.insertAdjacentHTML("beforeend", '<section class="help-card organization-treasury"><div class="section-heading"><div><div class="eyebrow">FUNDUSZ ORGANIZACJI</div><h3>Wspólny skarbiec</h3><p class="muted">Członkowie mogą wpłacać gotówkę. Wypłaty są dostępne dla lidera.</p></div><strong class="organization-treasury-balance">' +
        cash(organizationTreasury.balanceCents) + '</strong></div><div class="organization-treasury-controls"><input id="organization-treasury-amount" type="number" min="0.01" step="0.01" placeholder="Kwota w zł" aria-label="Kwota w złotych"><button class="primary" onclick="transferOrganizationTreasury(\'deposit\')">Wpłać</button>' +
        (organizationTreasury.canWithdraw ? '<button class="secondary" onclick="transferOrganizationTreasury(\'withdraw\')">Wypłać</button>' : '') + '</div><div class="organization-treasury-history">' +
        (treasuryTransactions || '<p class="muted">Brak operacji w skarbcu.</p>') + '</div></section>');
      panel.insertAdjacentHTML("beforeend", '<section class="help-card organization-chat"><div class="section-heading"><div><div class="eyebrow">ŁĄCZNOŚĆ EKIPY</div><h3>Czat organizacji</h3><p class="muted">Wiadomości widzą tylko członkowie organizacji.</p></div></div>' +
        '<div id="organization-chat-messages" class="organization-chat-messages">' +
        (chatMessages || '<p class="muted">Historia czatu jest pusta. Napisz pierwszą wiadomość.</p>') + '</div>' +
        '<div class="organization-chat-compose"><textarea id="organization-chat-input" maxlength="' +
        Number(organizationChatSettings.maxLength) + '" rows="2" placeholder="Napisz do organizacji"></textarea>' +
        '<button class="primary" onclick="sendOrganizationChat()">Wyślij</button></div></section>');
      return;
    }
    panel.innerHTML = `
      <article class="help-card">
        <h3>Utwórz organizację</h3>
        <p>Opłata założeniowa: ${cash(world.organizationFee || 0)}</p>
        <div class="shop-control">
          <input id="organization-name" maxlength="32" placeholder="Nazwa organizacji">
          <button class="primary" onclick="createOrganization()">Załóż</button>
        </div>
        <p>Zaproszenia od liderów znajdziesz poniżej.</p>
      </article>${invitations}`;
  }
  function renderPlayerEvents() {
    var panel = document.getElementById("player-events-panel");
    if (!panel) return;
    var now = Date.now();
    var cards = playerEvents.map(function (event) {
      var full = Number(event.capacity) > 0 && Number(event.attendees) >= Number(event.capacity);
      var attendeeList = (event.attendeeList || []).map(function (attendee) {
        var marked = attendee.attended === true ? "Obecny" : attendee.attended === false ? "Nieobecny" : "Nieoznaczony";
        var attendanceActions = event.type === "quiz" || event.type === "race" || event.type === "derby" ? '<small>Udział potwierdza się automatycznie po grze.</small>' : Number(event.startsAt) <= Math.floor(now / 1000)
          ? '<div class="admin-buttons"><button class="secondary" onclick="markPlayerEventAttendance(' + Number(event.id) + ',' + Number(attendee.id) + ',true)">Obecny · 30 XP</button>' +
            '<button class="secondary" onclick="markPlayerEventAttendance(' + Number(event.id) + ',' + Number(attendee.id) + ',false)">Nieobecny</button></div>'
          : '<small>Oznaczysz obecność po rozpoczęciu wydarzenia.</small>';
        return '<article class="event-attendee"><div><strong>' + esc(attendee.name) + '</strong><small>' + marked + '</small></div>' +
          attendanceActions + '</article>';
      }).join("");
      var quizRunning = event.type === "quiz" && event.quizStatus === "running";
      var quizDone = event.type === "quiz" && (event.quizStatus === "completed" || event.quizStatus === "cancelled");
      var raceRunning = event.type === "race" && event.raceStatus === "running";
      var raceDone = event.type === "race" && (event.raceStatus === "completed" || event.raceStatus === "cancelled");
      var derbyRunning = event.type === "derby" && event.derbyStatus === "running";
      var derbyDone = event.type === "derby" && (event.derbyStatus === "completed" || event.derbyStatus === "cancelled");
      var raceMeta = event.type === "race" ? '<div class="event-meta"><span>' + esc(event.raceCourseLabel || "Trasa miejska") + '</span><span>Wyścig: ' + (raceRunning ? 'w trakcie' : raceDone ? 'zakończony' : 'zapisy otwarte') + '</span>' + (event.racePosition ? '<span>Twoje miejsce: ' + Number(event.racePosition) + ' · ' + (Number(event.raceTimeMs) / 1000).toFixed(2) + ' s</span>' : '') + '</div>' : '';
      var raceAction = event.type === "race" && event.isHost && event.raceStatus === "registration" && Number(event.startsAt) <= Math.floor(now / 1000)
        ? '<button class="primary" ' + ((event.attendeeList || []).length < 2 ? 'disabled title="Potrzeba co najmniej dwóch kierowców"' : '') + ' onclick="send(\'startPlayerEventRace\',' + Number(event.id) + ')">Rozpocznij wyścig</button>'
        : event.type === "race" && event.isHost && raceRunning ? '<span class="pill">Wyścig trwa · czekaj na wyniki</span>' : '';
      var derbyMeta = event.type === "derby" ? '<div class="event-meta"><span>Derby samochodowe · arena ' + (Number(event.derbyRadius) || 120) + ' m</span><span>' + (derbyRunning ? 'w trakcie' : derbyDone ? 'zakończone' : 'zapisy otwarte') + '</span>' + (event.derbyPosition ? '<span>Twoje miejsce: ' + Number(event.derbyPosition) + '</span>' : '') + '</div>' : '';
      var derbyAction = event.type === "derby" && event.isHost && event.derbyStatus === "registration" && Number(event.startsAt) <= Math.floor(now / 1000)
        ? '<button class="primary" ' + ((event.attendeeList || []).length < 2 ? 'disabled title="Potrzeba co najmniej dwóch kierowców"' : '') + ' onclick="send(\'startPlayerEventDerby\',' + Number(event.id) + ')">Rozpocznij derby</button>'
        : event.type === "derby" && event.isHost && derbyRunning ? '<span class="pill">Derby trwają · arena jest aktywna</span>' : '';
      var quizMeta = event.type === "quiz" ? '<div class="event-meta"><span>OX: ' + (event.quizStatus === "running" ? 'runda ' + Number(event.quizRound) + ' / ' + Number(event.quizRounds) : event.quizStatus === "completed" ? 'zakończony' : event.quizStatus === "cancelled" ? 'odwołany' : 'zapisy otwarte') + '</span>' + (event.quizScore != null ? '<span>Twój wynik: ' + Number(event.quizScore) + (event.quizPosition ? ' · miejsce ' + Number(event.quizPosition) : '') + '</span>' : '') + '</div>' : '';
      var controls = event.isHost
        ? '<div class="event-controls">' + (event.type === "quiz" && event.quizStatus === "registration" && Number(event.startsAt) <= Math.floor(now / 1000) ? '<button class="primary" ' + ((event.attendeeList || []).length < 2 ? 'disabled title="Potrzeba co najmniej dwóch zapisanych graczy online"' : '') + ' onclick="send(\'startPlayerEventQuiz\',' + Number(event.id) + ')">Rozpocznij OX</button>' : '') + (Number(event.startsAt) <= Math.floor(now / 1000) && !quizRunning && (event.type !== "quiz" || quizDone) && (event.type !== "race" || raceDone) && (event.type !== "derby" || derbyDone) ? '<button class="secondary" onclick="send(\'completePlayerEvent\',' + Number(event.id) + ')">Zamknij wydarzenie</button>' : '') +
          '<button class="danger" onclick="send(\'cancelPlayerEvent\',' + Number(event.id) + ')">Odwołaj</button></div>' +
          '<div class="event-attendees"><strong>Zapisy · ' + (event.attendeeList || []).length + '</strong><small>' + (event.type === "quiz" ? 'W OX wezmą udział zapisani gracze online. Za udział otrzymują postęp specjalizacji wydarzeń.' : event.type === "derby" ? 'Kierowcy muszą być zapisani, być kierowcą pojazdu i stać w punkcie areny. Odpadają po zniszczeniu auta, opuszczeniu go albo areny.' : 'Potwierdzenie obecności po starcie przyznaje uczestnikowi 30 XP.') + '</small>' + (event.type === "quiz" && (quizRunning || quizDone) || event.type === "race" && (raceRunning || raceDone) || event.type === "derby" && (derbyRunning || derbyDone) ? '' : (attendeeList || '<p class="muted">Nikt jeszcze się nie zapisał.</p>')) +
          (Number(event.startsAt) > Math.floor(now / 1000) ? '<small>Lista obecności otworzy się po rozpoczęciu wydarzenia.</small>' : '') + '</div>'
        : (quizRunning || quizDone || raceRunning || raceDone || derbyRunning || derbyDone ? '<span class="pill">' + (quizRunning ? 'Quiz w trakcie' : quizDone ? 'Quiz zakończony' : raceRunning ? 'Wyścig w trakcie' : raceDone ? 'Wyścig zakończony' : derbyRunning ? 'Derby w trakcie' : 'Derby zakończone') + '</span>' : event.joined
          ? '<button class="secondary" onclick="send(\'leavePlayerEvent\',' + Number(event.id) + ')">Zrezygnuj z udziału</button>'
          : '<button class="primary" ' + (full ? 'disabled' : '') + ' onclick="send(\'joinPlayerEvent\',' + Number(event.id) + ')">' + (full ? 'Brak miejsc' : 'Zapisz się') + '</button>');
      return '<article class="help-card player-event-card"><div class="eyebrow">' + esc(event.typeName) + ' · ' + esc(event.host) + '</div><h3>' + esc(event.title) +
        '</h3><p>' + esc(event.description) + '</p><div class="event-meta"><span>📍 ' + esc(event.location) + '</span><span>🕒 ' + esc(new Date(Number(event.startsAt) * 1000).toLocaleString()) +
        '</span><span>👥 ' + Number(event.attendees) + (Number(event.capacity) > 0 ? ' / ' + Number(event.capacity) : ' · bez limitu') + '</span></div>' + quizMeta + raceMeta + derbyMeta + controls + raceAction + derbyAction + (event.waypoint && (event.isHost || event.joined) ? '<button class=secondary onclick=window.requestPlayerEventWaypoint(' + Number(event.id) + ')>Trasa</button>' : '') + '</article>';
    }).join("");
    var start = new Date(Date.now() + 30 * 60000);
    start.setMinutes(Math.ceil(start.getMinutes() / 15) * 15, 0, 0);
    var localDate = new Date(start.getTime() - start.getTimezoneOffset() * 60000).toISOString().slice(0, 16);
    panel.innerHTML = '<article class="help-card event-create"><div class="eyebrow">ZBUDUJ AKTYWNOŚĆ DLA INNYCH</div><h3>Zorganizuj wydarzenie</h3><p class="muted">Limit rosnie wraz ze specjalizacja organizatora i siega 6 otwartych wydarzen. Termin: od 10 minut do 30 dni.</p>' +
      '<div class="event-form"><input id="event-title" maxlength="64" placeholder="Nazwa wydarzenia (min. 4 znaki)"><select id="event-type" onchange="window.updatePlayerEventCourseVisibility()"><option value="race">Wyścig</option><option value="derby">Derby samochodowe</option><option value="meetup">Spotkanie</option><option value="tournament">Turniej</option><option value="convoy">Konwój</option><option value="quiz">OX / Prawda czy fałsz</option><option value="other">Inne</option></select>' +
      '<label id="event-race-course-wrap" class="muted">Trasa wyscigu<select id="event-race-course"><option value="taxi">Petla miejska</option><option value="bus">Linia autobusowa</option><option value="courier">Kurier Los Santos</option><option value="trucker">Transport ciezarowy</option><option value="warehouse">Magazyny LS</option><option value="cleaner">Sluzby miejskie</option></select></label><input id="event-location" maxlength="64" placeholder="Miejsce zbiórki"><input id="event-start" type="datetime-local" value="' + localDate + '"><input id="event-capacity" type="number" min="0" max="500" value="0" aria-label="Limit uczestników"><textarea id="event-description" maxlength="500" rows="3" placeholder="Opis, zasady i informacje dla uczestników (min. 10 znaków)"></textarea><button class="primary" onclick="createPlayerEvent()">Opublikuj wydarzenie</button></div></article>' +
      (cards || '<article class="help-card"><h3>Brak nadchodzących wydarzeń</h3><p class="muted">Utwórz pierwsze spotkanie, wyścig lub turniej. Wydarzenia pojawią się tutaj dla wszystkich graczy.</p></article>');
  }
  window.updatePlayerEvents = function (rows) {
    playerEvents = Array.isArray(rows) ? rows : [];
    renderPlayerEvents();
    window.updatePlayerEventCourseVisibility();
    if (isPageVisible("activityHub")) renderActivityHub();
  };
  window.updatePlayerEventCourseVisibility = function () {
    var type = document.getElementById("event-type");
    var wrap = document.getElementById("event-race-course-wrap");
    if (wrap && type) wrap.classList.toggle("hidden", type.value !== "race");
  };
  window.updatePlayerEventRaceStatus = function (eventId, status, position, elapsedMs) {
    var event = playerEvents.find(function (row) { return Number(row.id) === Number(eventId); });
    if (!event) return;
    event.raceStatus = String(status || "registration");
    event.racePosition = Number(position) > 0 ? Number(position) : null;
    event.raceTimeMs = Number(elapsedMs) > 0 ? Number(elapsedMs) : null;
    renderPlayerEvents();
  };
  window.updatePlayerEventDerbyStatus = function (eventId, status, position) {
    var event = playerEvents.find(function (row) { return Number(row.id) === Number(eventId); });
    if (!event) return;
    event.derbyStatus = String(status || "registration");
    event.derbyPosition = Number(position) > 0 ? Number(position) : null;
    renderPlayerEvents();
  };
  window.requestPlayerEventWaypoint = function (eventId) {
    send("setPlayerEventWaypoint", Number(eventId) || 0);
  };
  window.showPlayerQuizQuestion = function (data) {
    data = data || {};
    activePlayerQuiz = data;
    var overlay = document.getElementById("player-quiz-overlay");
    if (!overlay) return;
    document.getElementById("player-quiz-title").textContent = data.title || "OX";
    document.getElementById("player-quiz-round").textContent = "Runda " + Number(data.round || 1) + " / " + Number(data.rounds || 1);
    document.getElementById("player-quiz-prompt").textContent = data.prompt || "Prawda czy fałsz?";
    document.getElementById("player-quiz-feedback").textContent = "Wybierz odpowiedź przed końcem czasu.";
    document.getElementById("player-quiz-answer-true").disabled = false;
    document.getElementById("player-quiz-answer-false").disabled = false;
    overlay.classList.remove("hidden");
    if (playerQuizTimer) clearInterval(playerQuizTimer);
    var remaining = Number(data.durationSeconds || 20);
    var timer = document.getElementById("player-quiz-timer");
    var update = function () { timer.textContent = "Pozostało: " + Math.max(0, remaining) + " s"; remaining -= 1; };
    update();
    playerQuizTimer = setInterval(update, 1000);
  };
  window.submitPlayerQuizAnswer = function (answerIndex) {
    if (!activePlayerQuiz) return;
    document.getElementById("player-quiz-answer-true").disabled = true;
    document.getElementById("player-quiz-answer-false").disabled = true;
    document.getElementById("player-quiz-feedback").textContent = "Odpowiedź zapisana.";
    send("answerPlayerEventQuiz", JSON.stringify({ eventId: Number(activePlayerQuiz.eventId), round: Number(activePlayerQuiz.round), answerIndex: Number(answerIndex) }));
  };
  window.updatePlayerQuizAnswerResult = function (correct, score, round) {
    var feedback = document.getElementById("player-quiz-feedback");
    if (feedback) feedback.textContent = (correct ? "Dobra odpowiedź!" : "Tym razem nie." ) + " Wynik: " + Number(score) + " pkt · runda " + Number(round) + ".";
  };
  window.finishPlayerQuiz = function (eventId, score, position, reward) {
    if (playerQuizTimer) clearInterval(playerQuizTimer);
    playerQuizTimer = null;
    activePlayerQuiz = null;
    var overlay = document.getElementById("player-quiz-overlay");
    if (!overlay) return;
    document.getElementById("player-quiz-title").textContent = Number(position) > 0 ? "Quiz zakończony · miejsce " + Number(position) : "Quiz zakończony";
    document.getElementById("player-quiz-round").textContent = "Wynik: " + Number(score) + " pkt";
    document.getElementById("player-quiz-prompt").textContent = Number(reward) > 0 ? "Nagroda: " + cash(Number(reward)) : "Dziękujemy za udział!";
    document.getElementById("player-quiz-feedback").textContent = "Wydarzenie zapisane w panelu społeczności.";
    document.getElementById("player-quiz-answer-true").classList.add("hidden");
    document.getElementById("player-quiz-answer-false").classList.add("hidden");
    setTimeout(function () { overlay.classList.add("hidden"); document.getElementById("player-quiz-answer-true").classList.remove("hidden"); document.getElementById("player-quiz-answer-false").classList.remove("hidden"); }, 5000);
  };
  function renderCommunitySuggestions() {
    var panel = document.getElementById("community-suggestions-panel");
    if (!panel) return;
    var categoryOptions = Object.keys(communitySuggestions.categories || {}).map(function (key) {
      return '<option value="' + esc(key) + '">' + esc(communitySuggestions.categories[key]) + '</option>';
    }).join("");
    var cards = (communitySuggestions.suggestions || []).map(function (item) {
      var voteClosed = item.status === "implemented" || item.status === "declined";
      var comments = (item.comments || []).map(function (comment) {
        return '<article class="business-stock-row"><span><strong>' + esc(comment.author) + '</strong> · ' + esc(comment.body) + '</span><small>' + esc(comment.createdAt) + '</small></article>';
      }).join("");
      var statusHistory = (item.statusHistory || []).map(function (entry) {
        return '<article class="business-stock-row"><span>' + esc(entry.actor) + ' · ' + esc(entry.from) + ' → ' + esc(entry.to) + (entry.note ? '<br>' + esc(entry.note) : '') + '</span><small>' + esc(entry.createdAt) + '</small></article>';
      }).join("");
      var statusControl = item.canModerate ? '<div class="business-form"><select id="suggestion-status-' + Number(item.id) + '">' +
        Object.keys(communitySuggestions.statuses || {}).map(function (key) {
          return '<option value="' + esc(key) + '" ' + (key === item.status ? 'selected' : '') + '>' + esc(communitySuggestions.statuses[key]) + '</option>';
        }).join("") + '</select><input id="suggestion-note-' + Number(item.id) + '" maxlength="300" placeholder="Notatka dla graczy (opcjonalna)"><button class="secondary" onclick="moderateCommunitySuggestion(' + Number(item.id) + ')">Zapisz status</button></div>' : '';
      return '<article class="help-card suggestion-card"><div class="eyebrow">' + esc(item.categoryName) + ' · ' + esc(item.author) + ' · ' + esc(item.statusName) + '</div><h3>' + esc(item.title) +
        '</h3><p>' + esc(item.details).replace(/\n/g, "<br>") + '</p>' +
        '<div class="business-meta"><span>Popiera: ' + Number(item.support) + '</span><span>Nie popiera: ' + Number(item.oppose) + '</span><span>Komentarze: ' + Number(item.commentCount) + '</span></div>' +
        '<div class="business-card-actions"><button class="primary" ' + (voteClosed ? 'disabled' : '') + ' onclick="voteCommunitySuggestion(' + Number(item.id) + ',\'support\')">' + (item.myVote === "support" ? 'Cofnij poparcie' : 'Popieram') + '</button>' +
        '<button class="secondary" ' + (voteClosed ? 'disabled' : '') + ' onclick="voteCommunitySuggestion(' + Number(item.id) + ',\'oppose\')">' + (item.myVote === "oppose" ? 'Cofnij sprzeciw' : 'Nie popieram') + '</button></div>' +
        (statusHistory ? '<div class="business-stock-history"><h4>Historia decyzji</h4>' + statusHistory + '</div>' : '') +
        '<div class="business-stock-history"><h4>Dyskusja</h4>' + (comments || '<p class="muted">Brak komentarzy.</p>') + '<div class="business-form"><textarea id="suggestion-comment-' + Number(item.id) + '" maxlength="500" rows="2" placeholder="Dodaj komentarz"></textarea><button class="secondary" onclick="commentCommunitySuggestion(' + Number(item.id) + ')">Skomentuj</button></div></div>' +
        statusControl + '</article>';
    }).join("");
    panel.innerHTML = '<section class="help-card suggestion-create"><div class="eyebrow">POMYSŁ NA ROZWÓJ SERWERA</div><h3>Dodaj propozycję</h3><p class="muted">Do 3 propozycji dziennie. Opisz konkretnie, co ma się zmienić i jak wpłynie to na rozgrywkę.</p>' +
      '<div class="business-form"><input id="suggestion-title" maxlength="80" placeholder="Krótki tytuł (5–80 znaków)"><select id="suggestion-category">' + categoryOptions + '</select><textarea id="suggestion-details" maxlength="1000" rows="4" placeholder="Opis pomysłu i uzasadnienie (20–1000 znaków)"></textarea><button class="primary" onclick="submitCommunitySuggestion()">Opublikuj propozycję</button></div></section>' +
      (cards || '<article class="help-card"><p class="muted">Nie ma jeszcze propozycji. Zainicjuj dyskusję o kolejnych funkcjach.</p></article>');
  }
  window.updateCommunitySuggestions = function (data) {
    communitySuggestions = data || { suggestions: [], categories: {}, statuses: {} };
    communitySuggestions.suggestions = Array.isArray(communitySuggestions.suggestions) ? communitySuggestions.suggestions : [];
    renderCommunitySuggestions();
  };
  window.submitCommunitySuggestion = function () {
    send("submitCommunitySuggestion", JSON.stringify({
      title: document.getElementById("suggestion-title").value,
      category: document.getElementById("suggestion-category").value,
      details: document.getElementById("suggestion-details").value,
    }));
  };
  window.voteCommunitySuggestion = function (id, vote) {
    send("voteCommunitySuggestion", JSON.stringify({ id: Number(id), vote: vote }));
  };
  window.commentCommunitySuggestion = function (id) {
    var field = document.getElementById("suggestion-comment-" + Number(id));
    if (field) send("commentCommunitySuggestion", JSON.stringify({ id: Number(id), body: field.value }));
  };
  window.moderateCommunitySuggestion = function (id) {
    send("moderateCommunitySuggestion", JSON.stringify({
      id: Number(id),
      status: document.getElementById("suggestion-status-" + Number(id)).value,
      note: document.getElementById("suggestion-note-" + Number(id)).value,
    }));
  };
  window.createPlayerEvent = function () {
    var startsAt = Math.floor(new Date(document.getElementById("event-start").value).getTime() / 1000);
    if (!Number.isFinite(startsAt)) { window.notify("Wybierz prawidłowy termin wydarzenia.", "error"); return; }
    var payload = {
      title: document.getElementById("event-title").value,
      type: document.getElementById("event-type").value,
      raceCourseKey: document.getElementById("event-race-course").value,
      location: document.getElementById("event-location").value,
      startsAt: startsAt,
      capacity: document.getElementById("event-capacity").value,
      description: document.getElementById("event-description").value,
    };
    send("createPlayerEvent", JSON.stringify(payload));
  };
  window.markPlayerEventAttendance = function (eventId, accountId, attended) {
    send("markPlayerEventAttendance", JSON.stringify({ id: eventId, accountId: accountId, attended: attended }));
  };
  function renderBusinesses() {
    var panel = document.getElementById("businesses-panel");
    if (!panel) return;
    var current = businessesData.myBusiness;
    var members = current && current.members ? current.members.map(function (member) {
      var contract = current.role === "owner" && member.role === "employee"
        ? '<div class="business-form"><input id="business-position-' + Number(member.id) + '" maxlength="32" value="' + esc(member.position || '') + '" placeholder="Stanowisko"><input id="business-wage-' + Number(member.id) + '" type="number" min="0" max="5000" step="0.01" value="' + (Number(member.wageCents || 0) / 100).toFixed(2) + '" placeholder="Stawka zł/h"><button class="secondary" onclick="saveBusinessEmploymentContract(' + Number(member.id) + ',' + Number(current.id) + ')">Zapisz umowę</button></div>' :
        (member.position ? '<small>Umowa: ' + esc(member.position) + ' · ' + cash(member.wageCents) + '/h</small>' : '');
      return '<article class="business-member"><div><strong>' + esc(member.name) + '</strong><small>' +
        (member.role === "owner" ? "Właściciel" : "Pracownik") + (member.joinedAt ? ' · od ' + esc(member.joinedAt) : '') +
        '</small>' + contract + '</div></article>';
    }).join("") : "";
    var applications = current && current.applications ? current.applications.map(function (application) {
      return '<article class="business-application"><div><strong>' + esc(application.applicant) + '</strong><p>' + esc(application.message) +
        '</p><small>' + esc(application.createdAt || "") + '</small></div><div class="admin-buttons"><button class="primary" onclick="reviewPlayerBusinessApplication(' +
        Number(application.id) + ',\'accept\')">Przyjmij</button><button class="danger" onclick="reviewPlayerBusinessApplication(' +
        Number(application.id) + ',\'reject\')">Odrzuć</button></div></article>';
    }).join("") : "";
    var stations = current && current.stations ? current.stations.map(function (station) {
      return '<article class="business-station"><div><strong>' + esc(station.name) + '</strong><small>' + esc(station.typeName) +
        ' · LS ' + Number(station.x).toFixed(1) + ', ' + Number(station.y).toFixed(1) + '</small></div><button class="secondary" onclick="send(\'openBusinessStation\',' +
        Number(station.id) + ')">Otwórz na miejscu</button></article>';
    }).join("") : "";
    var companyVehicles = current && current.vehicles ? current.vehicles.map(function (vehicle) {
      return '<article class="business-station"><div><strong>' + esc(vehicle.name) + '</strong><small>Model ' + Number(vehicle.model) + ' · własność: ' + esc(vehicle.owner) + '</small></div>' +
        (vehicle.isOut ? '<span class="business-status">Na mieście · odstaw przy garażu</span>' : '<div class="admin-buttons"><button class="primary" onclick="send(\'spawnBusinessVehicle\',' + Number(vehicle.id) + ')">Wyciągnij przy garażu</button>' +
          (current.role === "owner" ? '<button class="danger" onclick="send(\'removeBusinessVehicle\',' + Number(vehicle.id) + ')">Usuń z floty</button>' : '') + '</div>') + '</article>';
    }).join("") : "";
    var availableCompanyVehicles = current && current.availableVehicles ? current.availableVehicles.map(function (vehicle) {
      return '<option value="' + Number(vehicle.id) + '">' + esc(vehicle.name) + ' · ID ' + Number(vehicle.id) + '</option>';
    }).join("") : "";
    var myCard = current ? '<section class="help-card business-current"><div class="eyebrow">TWOJA FIRMA · ' + esc(current.typeName) + '</div><h3>' +
      esc(current.name) + '</h3><p>' + esc(current.description) + '</p><div class="business-members"><div class="section-heading"><h4>Zespół</h4><strong>' +
      (current.members || []).length + ' / 30</strong></div>' + (members || '<p class="muted">Brak członków.</p>') + '</div>' +
      (current.role === "owner" ? '<div class="business-applications"><div class="section-heading"><h4>Podania o dołączenie</h4><strong>' +
        (current.applications || []).length + '</strong></div>' + (applications || '<p class="muted">Nie ma nowych podań.</p>') +
        '<button class="danger" onclick="send(\'closePlayerBusiness\',' + Number(current.id) + ')">Zamknij firmę</button></div>' :
        '<button class="secondary" onclick="send(\'leavePlayerBusiness\',' + Number(current.id) + ')">Opuść firmę</button>') + '</section>' : "";
    if (current) {
      myCard = myCard.slice(0, -10) + '<div class="business-stations"><div class="section-heading"><h4>Oddziały i stacje</h4><strong>' +
        (current.stations || []).length + ' / 6</strong></div>' + (stations || '<p class="muted">Firma nie ma jeszcze fizycznych punktów.</p>') +
        (current.role === "owner" && (current.stations || []).length < 6 ? '<div class="business-form station-create-form"><select id="business-station-type"><option value="shop">Sklep</option><option value="warehouse">Magazyn</option><option value="workshop">Warsztat</option><option value="depot">Baza transportu</option><option value="office">Biuro</option><option value="fuel_station">Stacja paliw</option></select><input id="business-station-name" maxlength="48" placeholder="Nazwa punktu"><button class="primary" onclick="createBusinessStation()">Ustaw tutaj</button><small>Użyj przy docelowym miejscu w świecie gry. Stację można dodać tylko raz dla każdego rodzaju.</small></div>' : '') + '</div></section>';
      myCard = myCard.slice(0, -10) + '<div class="business-stations"><div class="section-heading"><h4>Flota firmy</h4><strong>' +
        (current.vehicles || []).length + ' / 20</strong></div>' + (companyVehicles || '<p class="muted">Firma nie ma jeszcze przypisanych pojazdów.</p>') +
        (current.role === "owner" && (current.vehicles || []).length < 20 ? '<div class="business-form"><select id="business-vehicle-select"><option value="">Wybierz własny pojazd</option>' + availableCompanyVehicles + '</select><button class="primary" onclick="assignBusinessVehicle()">Przypisz w garażu</button><small>Przypisywanie i usuwanie floty działa przy garażu. Pojazd pozostaje własnością właściciela firmy.</small></div>' : '') + '</div></section>';
    }
    var station = businessesData.station;
    var stationPanel = "";
    if (station) {
      var itemOptions = Object.keys(businessesData.itemCatalog || {}).sort().map(function (item) {
        return '<option value="' + esc(item) + '">' + esc(businessesData.itemCatalog[item]) + '</option>';
      }).join("");
      if (station.type === "warehouse") {
        var stockRows = (station.stock || []).map(function (item) {
          return '<article class="business-stock-row"><strong>' + esc(item.label) + '</strong><span>' + Number(item.amount) + ' szt.</span></article>';
        }).join("");
        var farmOfferRows = (station.farmMarketOffers || []).map(function (offer) {
          return '<article class="business-stock-row"><span><strong>' + esc(offer.label) + ' · ' + Number(offer.quantity) + ' szt.</strong><small>Sprzedawca: ' + esc(offer.seller) + ' · ' + cash(offer.unitPriceCents) + '/szt.</small></span>' +
            '<input id="business-farm-offer-' + Number(offer.id) + '" type="number" min="1" max="' + Math.min(Number(station.procurementMaxQuantity) || 100, Number(offer.quantity)) + '" value="' + Math.min(10, Number(offer.quantity)) + '"><button class="primary" onclick="buyBusinessFarmOffer(' + Number(offer.id) + ')">Kup do magazynu</button></article>';
        }).join("");
        var warehouseFinanceHistory = (station.history || []).filter(function (entry) { return entry.finance; }).map(function (entry) {
          var debit = entry.action === "withdrawal";
          return '<article class="business-stock-row"><span>' + esc(entry.actor) + ' · ' + esc(entry.memo) + '</span><strong>' + (debit ? '−' : '+') + cash(entry.amountCents) + '</strong></article>';
        }).join("");
        var inventoryHistory = (station.history || []).filter(function (entry) { return !entry.finance; }).map(function (entry) {
          return '<article class="business-stock-row"><span>' + esc(entry.actor) + ' · ' + (entry.action === "deposit" ? "dostawa" : entry.action === "withdraw" ? "pobranie" : "sprzedaż") + '</span><strong>' + esc(entry.item) + ' × ' + Number(entry.amount) + '</strong></article>';
        }).join("");
stationPanel = '<section class="help-card business-station-panel"><div class="eyebrow">' + esc(station.businessName) + ' · MAGAZYN</div><h3>' + esc(station.name) +
          '</h3><div class="business-stock-list">' + (stockRows || '<p class="muted">Magazyn jest pusty.</p>') + '</div>' +
          '<div class="business-form"><select id="business-stock-item">' + itemOptions + '</select><input id="business-stock-amount" type="number" min="1" max="1000" value="1"><button class="primary" onclick="transferBusinessStock(\'deposit\')">Odłóż z ekwipunku</button><button class="secondary" onclick="transferBusinessStock(\'withdraw\')">Pobierz do ekwipunku</button></div>' +
          '<div class="business-stock-history"><h4>Gielda farmy · zakup firmowy</h4><p class="muted">Wolne saldo: ' + cash(station.availableBalanceCents || 0) + ' z ' + cash(station.balanceCents || 0) + '. Limit zakupu: ' + Number(station.procurementMaxQuantity || 100) + ' szt. na oferte. Zarezerwowane wyplaty i premie za transport sa odlozone. Zakupione towary trafiaja prosto do magazynu.</p>' +
          (farmOfferRows || '<p class="muted">Brak aktualnych ofert pasujących do katalogu firmy.</p>') + '</div>' +
          '<div class="business-stock-history"><h4>Rozliczenia firmy</h4>' + (warehouseFinanceHistory || '<p class="muted">Brak zapisanych rozliczen.</p>') + '</div>' +
          '<div class="business-stock-history"><h4>Ostatnie ruchy towaru</h4>' + (inventoryHistory || '<p class="muted">Brak zapisanych operacji.</p>') + '</div></section>';
        stationPanel = stationPanel.replace("</section>", '<p class="muted">' +
          (station.role === "owner" ? "Wlasciciel moze kupowac z salda firmy. Pracownik zrobi zakup podczas aktywnej zmiany w tym magazynie." :
            station.activeShift ? "Zakup obciaza saldo firmy i jest rozliczany jako zadanie aktywnej zmiany." : "Rozpocznij zmiane w tym magazynie, aby kupowac jako pracownik.") +
          '</p></section>');
      } else if (station.type === "shop") {
        var products = (station.products || []).map(function (product) {
          return '<article class="business-product"><div><strong>' + esc(product.label) + '</strong><small>' + cash(product.priceCents) + ' · stan: ' + Number(product.stock) + '</small></div>' +
            (station.canManage ? '<span class="business-status">' + (product.enabled ? 'W sprzedaży' : 'Wstrzymany') + '</span>' : '<button class="primary" ' + (!product.enabled || Number(product.stock) < 1 ? 'disabled' : '') + ' onclick="purchaseBusinessProduct(\'' + esc(product.item) + '\')">Kup</button>') + '</article>';
        }).join("");
        var financeHistory = (station.history || []).filter(function (entry) { return entry.finance; }).map(function (entry) {
          var sign = entry.action === "withdrawal" || entry.memo === "Wypłata za zmianę" ? "−" : "+";
          return '<article class="business-stock-row"><span>' + esc(entry.actor) + ' · ' + esc(entry.memo) + '</span><strong>' + sign + cash(entry.amountCents) + '</strong></article>';
        }).join("");
        var productAdmin = station.canManage ? '<div class="business-form"><select id="business-product-item">' + itemOptions + '</select><input id="business-product-price" type="number" min="0.01" step="0.01" placeholder="Cena w zł"><button class="primary" onclick="saveBusinessProduct()">Dodaj lub zmień cenę</button><p class="muted">Produkt pojawi się w sklepie, gdy firma umieści go w magazynie.</p></div>' : '';
        stationPanel = '<section class="help-card business-station-panel"><div class="eyebrow">' + esc(station.businessName) + ' · SKLEP</div><h3>' + esc(station.name) +
          '</h3><div class="business-products">' + (products || '<p class="muted">Sklep nie ma jeszcze aktywnej oferty.</p>') + '</div>' + productAdmin +
          (station.isMember ? '<div class="business-finance"><h4>Saldo firmy</h4><strong>' + cash(station.balanceCents) + '</strong><h4>Ostatnie wpływy</h4>' + (financeHistory || '<p class="muted">Brak sprzedaży.</p>') + '</div>' : '') + '</section>';
      } else if (station.type === "fuel_station") {
        var fuelOrders = (station.fuelOrders || []).map(function (order) {
          return '<article class="business-stock-row"><span>' + esc(order.paidBy) + ' · dostawa ' + Number(order.liters) + ' l</span><strong>' + cash(order.totalCents) + '</strong></article>';
        }).join("");
        var fuelSales = (station.fuelSales || []).map(function (sale) {
          return '<article class="business-stock-row"><span>' + esc(sale.customer) + ' · tankowanie ' + Number(sale.liters).toFixed(1) + ' l</span><strong>+' + cash(sale.totalCents) + '</strong></article>';
        }).join("");
        var fuelManagement = station.canManage
          ? '<div class="business-form"><label for="business-fuel-price">Cena detaliczna (zł/l)</label><input id="business-fuel-price" type="number" min="1" max="25" step="0.01" value="' + (Number(station.fuelPriceCents) / 100).toFixed(2) + '"><button class="secondary" onclick="saveBusinessFuelPrice()">Zapisz cenę</button><label for="business-fuel-restock">Dostawa hurtowa (100–5000 l · 4,50 zł/l z Twojej gotówki)</label><input id="business-fuel-restock" type="number" min="100" max="5000" step="100" value="1000"><button class="primary" onclick="restockBusinessFuel()">Zamów i przyjmij dostawę</button><small>Zbiornik mieści do 20 000 l. Każde zamówienie i sprzedaż trafiają do historii.</small></div>' : '';
        stationPanel = '<section class="help-card business-station-panel"><div class="eyebrow">' + esc(station.businessName) + ' · STACJA PALIW</div><h3>' + esc(station.name) + '</h3>' +
          '<div class="business-meta"><span>Cena: ' + cash(station.fuelPriceCents) + '/l</span><span>Zapas: ' + Number(station.fuelStockLiters).toLocaleString('pl-PL', { maximumFractionDigits: 1 }) + ' / ' + Number(station.fuelCapacityLiters).toLocaleString('pl-PL', { maximumFractionDigits: 1 }) + ' l</span></div>' +
          '<p class="muted">Zatrzymaj pojazd przy dystrybutorze, aby zatankować według ceny tej firmy. Pojazdy firmowe są dostępne dla jej pracowników.</p>' + fuelManagement +
          (station.isMember ? '<div class="business-finance"><h4>Ostatnie sprzedaże</h4>' + (fuelSales || '<p class="muted">Brak transakcji paliwowych.</p>') + '<h4>Ostatnie dostawy hurtowe</h4>' + (fuelOrders || '<p class="muted">Brak zamówień paliwa.</p>') + '<h4>Saldo firmy</h4><strong>' + cash(station.balanceCents) + '</strong></div>' : '') + '</section>';
      } else if (station.type === "office") {
        var payrollRows = (station.payroll || []).map(function (entry) {
          return '<article class="business-stock-row"><span>' + esc(entry.employee) + '</span><strong>' + cash(entry.amountCents) +
            ' <button class="primary" onclick="send(\'payBusinessPayroll\',' + Number(entry.id) + ')">Wypłać</button></strong></article>';
        }).join("");
        var businessFundControls = station.canManage
          ? '<h4>Wolne saldo firmy</h4><strong>' + cash(station.availableBalanceCents) + '</strong><div class="business-form"><input id="business-funds-amount" type="number" min="1" max="1000000" step="0.01" placeholder="Kwota w zł"><button class="secondary" onclick="transferBusinessFunds(\'deposit\')">Wpłać do firmy</button><button class="primary" onclick="transferBusinessFunds(\'withdraw\')">Wypłać wolny zysk</button><small>Saldo pomniejsza zarezerwowane wyplaty i premie za dostawy.</small></div>' : '';
        var shiftHistoryRows = (station.shiftHistory || []).map(function (entry) {
          var status = entry.status === "paid" ? "wyplacona" : Number(entry.amountCents) > 0 ? "oczekuje" : "bez wyplaty";
          return '<article class="business-stock-row"><span>' + esc(entry.employee) + ' · ' + Number(entry.taskCount) + ' zlecen · ' +
            Math.floor(Number(entry.secondsWorked) / 60) + ' min · ' + esc(entry.endedAt || entry.startedAt || "") + '</span><strong>' +
            cash(entry.amountCents) + ' · ' + status + '</strong></article>';
        }).join("");
        stationPanel = '<section class="help-card business-station-panel"><div class="eyebrow">' + esc(station.businessName) + ' · BIURO</div><h3>' + esc(station.name) +
          '</h3><div class="business-finance"><h4>Zmiana pracownicza</h4>' + (station.activeShift
            ? '<p class="muted">Zmiana trwa. Stawka: ' + cash(station.activeShift.wageCents) + '/h. Wykonane zlecenia: ' + Number(station.activeShift.taskCount) + ' | czas: usluga 10 min, dostawa 15 min, sprzedaz i tankowanie 1 min, zakupy rolne 2 min; limit 12 godz.</p><button class="danger" onclick="businessShift(\'clockOutBusinessShift\')">Zakończ zmianę</button>'
            : '<p class="muted">Zmianę można rozpocząć, jeśli masz aktywną umowę.</p><button class="primary" onclick="businessShift(\'clockInBusinessShift\')">Rozpocznij zmianę</button>') +
          '<h4>Oczekujące wypłaty</h4>' + (payrollRows || '<p class="muted">Brak wypłat do rozliczenia.</p>') +
          '<h4>Historia zmian</h4>' + (shiftHistoryRows || '<p class="muted">Brak rozliczonych zmian.</p>') +
          '<h4>Saldo firmy</h4><strong>' + cash(station.balanceCents) + '</strong>' + businessFundControls + '</div></section>';
      } else {
        stationPanel = '<section class="help-card business-station-panel"><div class="eyebrow">' + esc(station.businessName) + ' · ' + esc(station.typeName) + '</div><h3>' + esc(station.name) + '</h3><p class="muted">Ten punkt jest zarejestrowany i gotowy do obsługi firmowych procesów.</p></section>';

      }
      if (station.isMember && station.type !== "office") {
        var shiftControls = '<div class="business-finance"><h4>Zmiana pracownicza</h4>' + (station.activeShift
          ? '<p class="muted">Zlecenia: ' + Number(station.activeShift.taskCount) + ' · czas zalezy od zadania: usluga 10 min, dostawa 15 min, sprzedaz lub tankowanie 1 min, zakup rolny 2 min; limit 12 godz.</p><button class="danger" onclick="businessShift(\'clockOutBusinessShift\')">Zakoncz zmiane</button>'
          : '<p class="muted">Rozpocznij zmiane w tej firmie. Zaplata zalezy od wykonanych zlecen.</p><button class="primary" onclick="businessShift(\'clockInBusinessShift\')">Rozpocznij zmiane</button>') + '</div>';
        stationPanel = stationPanel.replace('</section>', shiftControls + '</section>');
      }
      var serviceStatusNames = { requested: "Oczekuje", in_progress: "W realizacji", completed: "Wykonane", cancelled: "Anulowane", declined: "Odrzucone" };
      var serviceEventNames = { requested: "Utworzenie", accepted: "Przyjęcie", reopened: "Powrót do kolejki", completed: "Rozliczenie", cancelled: "Anulowanie", declined: "Odrzucenie" };
      var serviceOffers = (station.serviceOffers || []).map(function (offer) {
        var controls = station.canManage
          ? '<button class="secondary" onclick="toggleBusinessService(' + Number(offer.id) + ',' + (offer.enabled ? 'false' : 'true') + ')">' + (offer.enabled ? 'Wstrzymaj' : 'Włącz') + '</button>'
          : station.isMember ? '<span class="business-status">' + (offer.enabled ? 'Aktywna' : 'Wstrzymana') + '</span>'
            : '<button class="primary" ' + (!offer.enabled ? 'disabled' : '') + ' onclick="requestBusinessService(' + Number(offer.id) + ')">Zamów usługę</button>';
        return '<article class="business-product"><div><strong>' + esc(offer.name) + '</strong><small>' + esc(offer.description) + '</small><small>' + cash(offer.priceCents) + '</small></div>' + controls + '</article>';
      }).join("");
      var serviceOrders = (station.serviceOrders || []).map(function (order) {
        var controls = '';
        var eventHistory = (order.events || []).map(function (event) {
          return '<small>' + esc(event.actor) + ' · ' + esc(serviceEventNames[event.type] || event.type) + (event.details ? ': ' + esc(event.details) : '') + ' · ' + esc(event.createdAt || '') + '</small>';
        }).join("");
        if (order.canAccept) controls += '<button class="primary" onclick="manageBusinessServiceOrder(\'acceptBusinessServiceOrder\',' + Number(order.id) + ')">Podejmij</button>';
        if (order.canComplete) controls += '<button class="primary" onclick="manageBusinessServiceOrder(\'completeBusinessServiceOrder\',' + Number(order.id) + ')">Rozlicz usługę</button>';
        if (order.canCancel) controls += '<button class="danger" onclick="manageBusinessServiceOrder(\'cancelBusinessServiceOrder\',' + Number(order.id) + ')">' + (station.isMember && order.status === 'requested' ? 'Odrzuć' : 'Anuluj') + '</button>';
        return '<article class="business-stock-row"><div><strong>' + esc(order.name) + ' · ' + esc(serviceStatusNames[order.status] || order.status) + '</strong><small>' + esc(order.customer) + (order.employee ? ' · obsługuje: ' + esc(order.employee) : '') + '</small>' +
          (order.note ? '<small>Uwagi: ' + esc(order.note) + '</small>' : '') + eventHistory + '</div><div><strong>' + cash(order.priceCents) + '</strong>' + (controls ? '<div class="admin-buttons">' + controls + '</div>' : '') + '</div></article>';
      }).join("");
      var serviceManagement = station.canManage
        ? '<div class="business-form"><input id="business-service-name" maxlength="64" placeholder="Nazwa usługi"><textarea id="business-service-description" maxlength="300" rows="2" placeholder="Opis zakresu usługi (10–300 znaków)"></textarea><input id="business-service-price" type="number" min="1" max="1000000" step="0.01" placeholder="Cena w zł"><button class="primary" onclick="saveBusinessServiceOffer()">Dodaj ofertę</button><small>Do 40 ofert na oddział. Zlecenie płaci dopiero po wykonaniu usługi.</small></div>' : '';
      stationPanel += '<section class="help-card business-service-panel"><div class="eyebrow">OFERTA FIRMY · ' + esc(station.name) + '</div><h3>Usługi</h3>' +
        (serviceOffers || '<p class="muted">Firma nie opublikowała tutaj usług.</p>') +
        (!station.isMember ? '<div class="business-form"><textarea id="business-service-note" maxlength="240" rows="2" placeholder="Uwagi do zamówienia (opcjonalnie)"></textarea></div>' : '') +
        serviceManagement + (station.isMember ? '<h4>Zlecenia oddziału</h4>' + (serviceOrders || '<p class="muted">Brak bieżących zleceń usług.</p>') :
          (serviceOrders ? '<h4>Twoje zlecenia w tym oddziale</h4>' + serviceOrders : '')) + '</section>';
      if (station.isMember) {
        if (station.type !== "warehouse") {
          var branchStock = (station.locationStock || []).map(function (item) {
            return '<article class="business-stock-row"><strong>' + esc(item.label) + '</strong><span>' + Number(item.amount) + ' szt.</span></article>';
          }).join("");
          stationPanel += '<section class="help-card business-location-stock"><div class="eyebrow">ZAPASY ODDZIAŁU</div><h3>' + esc(station.name) + '</h3>' +
            (branchStock || '<p class="muted">Ten oddział nie ma jeszcze dostarczonego towaru.</p>') + '</section>';
        }
        var transportOrders = (station.transportOrders || []).map(function (order) {
          var status = order.status === "in_transit" ? "W drodze · " + esc(order.driver || "kierowca") :
            order.status === "delivered" ? "Dostarczone" : order.status === "cancelled" ? "Anulowane" : "Oczekuje na kierowcę";
          var controls = order.canPickup
            ? '<button class="primary" onclick="pickupBusinessTransportOrder(' + Number(order.id) + ')">Odbierz ładunek w pojeździe firmowym</button>'
            : order.canDeliver
              ? '<button class="primary" onclick="deliverBusinessTransportOrder(' + Number(order.id) + ')">Potwierdź dostawę</button>' : '';
          if (order.canCancel) controls += '<button class="danger" onclick="cancelBusinessTransportOrder(' + Number(order.id) + ')">' +
            (order.status === "in_transit" ? "Przerwij i zwróć ładunek" : "Anuluj zlecenie") + '</button>';
          return '<article class="business-invoice"><div><div class="eyebrow">ZLECENIE T/' + Number(order.id) + ' · ' + status + '</div><h4>' + esc(order.itemLabel) + ' × ' + Number(order.quantity) + '</h4><p>' + esc(order.pickup) + ' → ' + esc(order.destination) + '</p><small>' + (order.destinationX != null ? 'Cel: ' + Number(order.destinationX).toFixed(0) + ', ' + Number(order.destinationY).toFixed(0) + ' · ' : '') + 'Kierowca: ' + esc(order.driver || 'brak') + '</small></div><div class="business-invoice-total"><strong>' + cash(order.rewardCents) + '</strong><span>Premia dla kierowcy</span>' + controls + '</div></article>';
        }).join("");
        var transportPanel = '<section class="help-card business-transport"><div class="eyebrow">LOGISTYKA · ' + esc(station.businessName) + '</div><h3>Zlecenia dostaw</h3>' +
          (transportOrders || '<p class="muted">Brak aktywnych i ostatnio zakończonych dostaw.</p>');
        if (station.type === "warehouse") {
          var transportDestinations = current && current.stations ? current.stations.filter(function (location) {
            return Number(location.id) !== Number(station.id) && ["shop", "workshop", "depot"].indexOf(location.type) !== -1;
          }).map(function (location) {
            return '<option value="' + Number(location.id) + '">' + esc(location.name) + ' · ' + esc(location.typeName) + '</option>';
          }).join("") : "";
          if (transportDestinations && station.canManage) {
            transportPanel += '<div class="business-form"><select id="business-transport-item">' + itemOptions + '</select><input id="business-transport-quantity" type="number" min="1" max="1000" value="1" placeholder="Ilość"><select id="business-transport-destination">' + transportDestinations + '</select><input id="business-transport-reward" type="number" min="10" max="50000" step="0.01" placeholder="Premia w zł"><button class="primary" onclick="createBusinessTransportOrder()">Opublikuj dostawę</button><small>Premia zostanie wypłacona z salda firmy po dostarczeniu. Kierowca musi prowadzić pojazd firmowy podczas odbioru i dostawy.</small></div>';
          }
        }
        stationPanel += transportPanel + '</section>';
      }
      if (station.isMember && (station.type === "office" || station.type === "shop" || station.type === "workshop")) {
        stationPanel += '<section class="help-card business-invoice-create"><div class="eyebrow">ROZLICZENIA · ' + esc(station.businessName) + '</div><h3>Wystaw fakturę</h3><div class="business-form"><input id="business-invoice-recipient" maxlength="24" placeholder="Login odbiorcy"><input id="business-invoice-title" maxlength="80" placeholder="Pozycja lub usługa"><textarea id="business-invoice-details" maxlength="400" rows="3" placeholder="Szczegóły wykonanej usługi lub uzgodnienia (10–400 znaków)"></textarea><input id="business-invoice-amount" type="number" min="0.01" max="1000000" step="0.01" placeholder="Kwota w zł"><select id="business-invoice-due"><option value="1">Termin: 1 dzień</option><option value="3">Termin: 3 dni</option><option value="7" selected>Termin: 7 dni</option><option value="14">Termin: 14 dni</option><option value="30">Termin: 30 dni</option></select><button class="primary" onclick="createBusinessInvoice()">Wystaw fakturę</button></div></section>';
      }
      if (station.isMember && (station.type === "office" || station.type === "workshop" || station.type === "depot")) {
        var relatedVehicles = current && current.vehicles ? current.vehicles.map(function (vehicle) {
          return '<option value="' + Number(vehicle.id) + '">' + esc(vehicle.name) + ' · ID ' + Number(vehicle.id) + '</option>';
        }).join("") : "";
        stationPanel += '<section class="help-card business-document-create"><div class="eyebrow">UMOWY I ZLECENIA · ' + esc(station.businessName) + '</div><h3>Wyślij dokument do podpisu</h3><div class="business-form"><input id="business-document-recipient" maxlength="24" placeholder="Login odbiorcy"><select id="business-document-type"><option value="employment">Umowa o pracę</option><option value="service">Umowa o usługę</option><option value="vehicle">Umowa pojazdowa</option><option value="transport">Zlecenie transportowe</option><option value="other">Dokument firmowy</option></select><input id="business-document-title" maxlength="96" placeholder="Tytuł dokumentu"><select id="business-document-vehicle"><option value="0">Bez przypisanego pojazdu</option>' + relatedVehicles + '</select><textarea id="business-document-body" maxlength="4000" rows="5" placeholder="Warunki, zakres prac, terminy i ustalenia (20–4000 znaków)"></textarea><button class="primary" onclick="createBusinessDocument()">Wyślij do odbiorcy</button></div></section>';
      }
    }
    var invoices = (businessesData.invoices || []).map(function (invoice) {
      var overdue = invoice.status === "open" && Number(invoice.dueAt) < Math.floor(Date.now() / 1000);
      var status = invoice.status === "paid" ? "Opłacona" : invoice.status === "cancelled" ? "Anulowana" : overdue ? "Po terminie" : "Do zapłaty";
      var controls = invoice.isRecipient && invoice.status === "open" && !overdue
        ? '<button class="primary" onclick="send(\'payBusinessInvoice\',' + Number(invoice.id) + ')">Zapłać gotówką</button>'
        : invoice.status === "open" && (invoice.isIssuer || invoice.isCompany)
          ? '<button class="danger" onclick="send(\'cancelBusinessInvoice\',' + Number(invoice.id) + ')">Anuluj</button>' : '';
      return '<article class="business-invoice"><div><div class="eyebrow">FAKTURA F/' + Number(invoice.id) + ' · ' + esc(invoice.business) + '</div><h4>' + esc(invoice.title) +
        '</h4><p>' + esc(invoice.details) + '</p><small>Wystawił: ' + esc(invoice.issuer) + ' · Odbiorca: ' + esc(invoice.customer) + ' · Termin: ' + esc(new Date(Number(invoice.dueAt) * 1000).toLocaleDateString()) + '</small></div><div class="business-invoice-total"><strong>' + cash(invoice.amountCents) + '</strong><span>' + status + '</span>' + controls + '</div></article>';
    }).join("");
    var invoicePanel = '<section class="help-card business-invoices"><div class="eyebrow">ROZLICZENIA</div><h3>Faktury</h3>' +
      (invoices || '<p class="muted">Nie masz jeszcze faktur od ani dla firm.</p>') + '</section>';
    var documents = (businessesData.documents || []).map(function (document) {
      var status = document.status === "signed" ? "Podpisany" : document.status === "rejected" ? "Odrzucony" : document.status === "void" ? "Wycofany" : "Oczekuje na podpis";
      var controls = document.isRecipient && document.status === "sent"
        ? '<button class="primary" onclick="send(\'signBusinessDocument\',' + Number(document.id) + ')">Podpisz</button><button class="danger" onclick="send(\'rejectBusinessDocument\',' + Number(document.id) + ')">Odrzuć</button>'
        : document.status === "sent" && (document.isCreator || document.isCompany)
          ? '<button class="secondary" onclick="send(\'voidBusinessDocument\',' + Number(document.id) + ')">Wycofaj</button>' : '';
      return '<article class="business-document"><div><div class="eyebrow">' + esc(document.typeName) + ' · ' + esc(document.business) + '</div><h4>' + esc(document.title) +
        '</h4><p>' + esc(document.body) + '</p><small>Wystawił: ' + esc(document.creator) + ' · Odbiorca: ' + esc(document.recipient) +
        (document.vehicle ? ' · Pojazd: ' + esc(document.vehicle) : '') + ' · ' + esc(document.createdAt || '') + '</small></div><div class="business-document-actions"><span class="business-status">' + status + '</span>' + controls + '</div></article>';
    }).join("");
    var documentsPanel = '<section class="help-card business-documents"><div class="eyebrow">DOKUMENTACJA</div><h3>Dokumenty firmy</h3>' +
      (documents || '<p class="muted">Nie masz dokumentów do podpisu ani archiwalnych umów.</p>') + '</section>';
    var reviewCandidates = (businessesData.serviceReviewCandidates || []).map(function (candidate) {
      return '<article class="business-document"><div><div class="eyebrow">' + esc(candidate.business) + ' · ' + esc(candidate.service) + '</div><small>Usługa opłacona · ' + cash(candidate.priceCents) + '</small>' +
        '<textarea id="business-review-body-' + Number(candidate.orderId) + '" maxlength="300" rows="2" placeholder="Opinia o obsłudze (opcjonalnie, do 300 znaków)"></textarea></div><div class="business-document-actions"><select id="business-review-rating-' + Number(candidate.orderId) + '" aria-label="Ocena firmy"><option value="5">5 · Świetnie</option><option value="4">4 · Dobrze</option><option value="3">3 · W porządku</option><option value="2">2 · Słabo</option><option value="1">1 · Źle</option></select><button class="primary" onclick="submitBusinessServiceReview(' + Number(candidate.orderId) + ')">Dodaj opinię</button></div></article>';
    }).join("");
    var serviceReviews = (businessesData.serviceReviews || []).map(function (review) {
      var replyForm = review.canReply ? '<div class="business-form"><textarea id="business-review-reply-' + Number(review.id) + '" maxlength="300" rows="2" placeholder="Odpowiedź właściciela (3–300 znaków)">' + esc(review.reply || '') + '</textarea><button class="secondary" onclick="replyBusinessServiceReview(' + Number(review.id) + ')">Zapisz odpowiedź</button></div>' : '';
      return '<article class="business-document"><div><div class="eyebrow">' + esc(review.business) + ' · ' + Number(review.rating) + ' / 5 · ' + esc(review.customer) + '</div><p>' + (review.body ? esc(review.body) : '<span class="muted">Ocena bez komentarza.</span>') + '</p>' +
        (review.reply ? '<small>Odpowiedź firmy: ' + esc(review.reply) + '</small>' : '') + '</div>' + replyForm + '</article>';
    }).join("");
    var reviewPanel = (reviewCandidates || serviceReviews) ? '<section class="help-card business-documents"><div class="eyebrow">JAKOŚĆ OBSŁUGI</div><h3>Opinie i oceny firm</h3>' +
      (reviewCandidates ? '<h4>Oceń wykonane usługi</h4>' + reviewCandidates : '') + (serviceReviews ? '<h4>Twoje opinie i opinie Twojej firmy</h4>' + serviceReviews : '') + '</section>' : '';
    var directory = (businessesData.businesses || []).map(function (business) {
      var controls = current
        ? (business.isMember ? '<span class="business-status">Twoja firma</span>' : '<span class="muted">Najpierw opuść obecną firmę, aby dołączyć do innej.</span>')
        : (business.hasApplied ? '<span class="business-status">Podanie oczekuje na rozpatrzenie</span>' :
          '<button class="secondary" onclick="toggleBusinessApplication(' + Number(business.id) + ')">Złóż podanie</button>' +
          '<div id="business-apply-form-' + Number(business.id) + '" class="business-apply-form hidden"><textarea id="business-apply-message-' + Number(business.id) + '" maxlength="400" rows="3" placeholder="Napisz kilka zdań o sobie (10–400 znaków)"></textarea>' +
          '<button class="primary" onclick="applyPlayerBusiness(' + Number(business.id) + ')">Wyślij podanie</button></div>');
      return '<article class="help-card business-card"><div class="eyebrow">' + esc(business.typeName) + ' · WŁAŚCICIEL: ' + esc(business.owner) +
        '</div><h3>' + esc(business.name) + '</h3><p>' + esc(business.description) + '</p><div class="business-meta"><span>👥 ' +
        Number(business.memberCount) + ' / 30</span><span>Ocena: ' + Number(business.rating).toFixed(1) + ' / 5 · ' + Number(business.reviewCount) + ' opinii</span></div><div class="business-card-actions">' + controls + '</div></article>';
    }).join("");
    var create = !current ? '<section class="help-card business-create"><div class="eyebrow">ROZWIJAJ POMYSŁ Z INNYMI GRACZAMI</div><h3>Załóż firmę</h3><p class="muted">Założyciel odpowiada za zespół i rozpatruje podania. Konto może należeć do jednej firmy naraz.</p>' +
      '<div class="business-form"><input id="business-name" maxlength="48" placeholder="Nazwa firmy"><select id="business-type"><option value="mechanic">Warsztat i motoryzacja</option><option value="transport">Transport</option><option value="media">Media i redakcja</option><option value="racing">Wyścigi i turnieje</option><option value="hospitality">Gastronomia i usługi</option><option value="other">Inne</option></select><textarea id="business-description" maxlength="400" rows="3" placeholder="Opisz działalność firmy (20–400 znaków)"></textarea><button class="primary" onclick="createPlayerBusiness()">Dodaj firmę do katalogu</button></div></section>' : "";
    panel.innerHTML = stationPanel + invoicePanel + documentsPanel + reviewPanel + myCard + create + '<div class="business-directory-heading"><div class="eyebrow">KATALOG SPOŁECZNOŚCI</div><h3>Aktywne firmy</h3></div>' +
      (directory || '<article class="help-card"><p class="muted">Katalog jest pusty. Załóż pierwszą firmę i zaproś graczy do zespołu.</p></article>');
  }
  window.updateBusinesses = function (data) {
    businessesData = data || { businesses: [], myBusiness: null };
    businessesData.businesses = Array.isArray(businessesData.businesses) ? businessesData.businesses : [];
    renderBusinesses();
    if (isPageVisible("activityHub")) renderActivityHub();
  };
  window.createPlayerBusiness = function () {
    var payload = {
      name: document.getElementById("business-name").value,
      type: document.getElementById("business-type").value,
      description: document.getElementById("business-description").value,
    };
    send("createPlayerBusiness", JSON.stringify(payload));
  };
  window.createBusinessStation = function () {
    send("createBusinessStation", JSON.stringify({
      type: document.getElementById("business-station-type").value,
      name: document.getElementById("business-station-name").value,
    }));
  };
  window.saveBusinessEmploymentContract = function (employeeId, businessId) {
    send("saveBusinessEmploymentContract", JSON.stringify({
      employeeId: Number(employeeId), businessId: Number(businessId),
      position: document.getElementById("business-position-" + Number(employeeId)).value,
      hourlyWage: document.getElementById("business-wage-" + Number(employeeId)).value,
    }));
  };
  window.businessShift = function (action) {
    send(action, JSON.stringify({ stationId: businessesData.station && businessesData.station.id }));
  };
  window.transferBusinessFunds = function (direction) {
    var station = businessesData.station;
    var amount = document.getElementById("business-funds-amount");
    if (!station || !amount) return;
    send("transferBusinessFunds", JSON.stringify({ stationId: station.id, direction: direction, amountCents: Math.round(Number(amount.value) * 100) }));
  };
  window.saveBusinessFuelPrice = function () {
    var station = businessesData.station;
    if (!station) return;
    send("setBusinessFuelPrice", JSON.stringify({ stationId: station.id, priceCents: Math.round(Number(document.getElementById("business-fuel-price").value) * 100) }));
  };
  window.restockBusinessFuel = function () {
    var station = businessesData.station;
    if (!station) return;
    send("restockBusinessFuel", JSON.stringify({ stationId: station.id, liters: Number(document.getElementById("business-fuel-restock").value) }));
  };
  window.saveBusinessServiceOffer = function () {
    var station = businessesData.station;
    if (!station) return;
    send("saveBusinessServiceOffer", JSON.stringify({
      stationId: station.id,
      name: document.getElementById("business-service-name").value,
      description: document.getElementById("business-service-description").value,
      priceCents: Math.round(Number(document.getElementById("business-service-price").value) * 100),
      enabled: true,
    }));
  };
  window.toggleBusinessService = function (offerId, enabled) {
    var station = businessesData.station;
    var offer = station && (station.serviceOffers || []).find(function (item) { return Number(item.id) === Number(offerId); });
    if (!station || !offer) return;
    send("saveBusinessServiceOffer", JSON.stringify({
      stationId: station.id, id: Number(offer.id), name: offer.name, description: offer.description,
      priceCents: Number(offer.priceCents), enabled: enabled,
    }));
  };
  window.requestBusinessService = function (offerId) {
    var station = businessesData.station;
    if (!station) return;
    var note = document.getElementById("business-service-note");
    send("requestBusinessService", JSON.stringify({ stationId: station.id, offerId: Number(offerId), note: note ? note.value : "" }));
  };
  window.manageBusinessServiceOrder = function (action, orderId) {
    var station = businessesData.station;
    if (!station) return;
    send(action, JSON.stringify({ stationId: station.id, id: Number(orderId) }));
  };
  window.submitBusinessServiceReview = function (orderId) {
    var rating = document.getElementById("business-review-rating-" + Number(orderId));
    var body = document.getElementById("business-review-body-" + Number(orderId));
    if (!rating || !body) return;
    send("submitBusinessServiceReview", JSON.stringify({ orderId: Number(orderId), rating: Number(rating.value), body: body.value }));
  };
  window.replyBusinessServiceReview = function (reviewId) {
    var body = document.getElementById("business-review-reply-" + Number(reviewId));
    if (!body) return;
    send("replyBusinessServiceReview", JSON.stringify({ reviewId: Number(reviewId), body: body.value }));
  };
  window.assignBusinessVehicle = function () {
    var select = document.getElementById("business-vehicle-select");
    if (!select || !select.value) { window.notify("Wybierz pojazd z listy.", "error"); return; }
    send("assignBusinessVehicle", Number(select.value));
  };
  window.transferBusinessStock = function (action) {
    send(action === "deposit" ? "depositBusinessStock" : "withdrawBusinessStock", JSON.stringify({
      stationId: businessesData.station && businessesData.station.id,
      item: document.getElementById("business-stock-item").value,
      amount: document.getElementById("business-stock-amount").value,
    }));
  };
  window.buyBusinessFarmOffer = function (listingId) {
    var quantity = document.getElementById("business-farm-offer-" + Number(listingId));
    send("buyBusinessFarmMarketOffer", JSON.stringify({
      stationId: businessesData.station && businessesData.station.id,
      listingId: Number(listingId),
      quantity: Number(quantity && quantity.value) || 1,
    }));
  };
  window.saveBusinessProduct = function () {
    send("saveBusinessProduct", JSON.stringify({
      stationId: businessesData.station && businessesData.station.id,
      item: document.getElementById("business-product-item").value,
      priceCents: Math.round(Number(document.getElementById("business-product-price").value) * 100),
    }));
  };
  window.purchaseBusinessProduct = function (item) {
    send("purchaseBusinessProduct", JSON.stringify({ stationId: businessesData.station && businessesData.station.id, item: item }));
  };
  window.createBusinessTransportOrder = function () {
    send("createBusinessTransportOrder", JSON.stringify({
      stationId: businessesData.station && businessesData.station.id,
      destinationId: Number(document.getElementById("business-transport-destination").value),
      item: document.getElementById("business-transport-item").value,
      quantity: Number(document.getElementById("business-transport-quantity").value),
      rewardCents: Math.round(Number(document.getElementById("business-transport-reward").value) * 100),
    }));
  };
  window.pickupBusinessTransportOrder = function (orderId) {
    send("pickupBusinessTransportOrder", JSON.stringify({ id: Number(orderId), stationId: businessesData.station && businessesData.station.id }));
  };
  window.deliverBusinessTransportOrder = function (orderId) {
    send("deliverBusinessTransportOrder", JSON.stringify({ id: Number(orderId), stationId: businessesData.station && businessesData.station.id }));
  };
  window.cancelBusinessTransportOrder = function (orderId) {
    send("cancelBusinessTransportOrder", JSON.stringify({ id: Number(orderId), stationId: businessesData.station && businessesData.station.id }));
  };
  window.createBusinessInvoice = function () {
    send("createBusinessInvoice", JSON.stringify({
      stationId: businessesData.station && businessesData.station.id,
      recipient: document.getElementById("business-invoice-recipient").value,
      title: document.getElementById("business-invoice-title").value,
      details: document.getElementById("business-invoice-details").value,
      amountCents: Math.round(Number(document.getElementById("business-invoice-amount").value) * 100),
      dueDays: document.getElementById("business-invoice-due").value,
    }));
  };
  window.createBusinessDocument = function () {
    send("createBusinessDocument", JSON.stringify({
      stationId: businessesData.station && businessesData.station.id,
      recipient: document.getElementById("business-document-recipient").value,
      type: document.getElementById("business-document-type").value,
      title: document.getElementById("business-document-title").value,
      vehicleId: Number(document.getElementById("business-document-vehicle").value),
      body: document.getElementById("business-document-body").value,
    }));
  };
  window.toggleBusinessApplication = function (businessId) {
    var form = document.getElementById("business-apply-form-" + Number(businessId));
    if (form) form.classList.toggle("hidden");
  };
  window.applyPlayerBusiness = function (businessId) {
    var field = document.getElementById("business-apply-message-" + Number(businessId));
    send("applyPlayerBusiness", JSON.stringify({ id: businessId, message: field ? field.value : "" }));
  };
  window.reviewPlayerBusinessApplication = function (applicationId, decision) {
    send("reviewPlayerBusinessApplication", JSON.stringify({ id: applicationId, decision: decision }));
  };
  window.updateOrganizationInvites = function (rows) {
    organizationInvites = Array.isArray(rows) ? rows : [];
    renderOrganization();
  };
  window.inviteOrganizationMember = function () {
    var input = document.getElementById("organization-invite-name");
    var username = input ? input.value.trim() : "";
    if (!username) {
      window.notify("Wpisz login gracza.", "error");
      return;
    }
    send("inviteOrganizationMember", username);
    input.value = "";
  };
  window.updateOrganizationChat = function (data) {
    data = data || {};
    organizationChatSettings.maxLength = Number(data.maximumLength) || organizationChatSettings.maxLength;
    organizationChatSettings.historyLimit = Number(data.historyLimit) || organizationChatSettings.historyLimit;
    organizationMessages = Array.isArray(data.messages) ? data.messages : [];
    renderOrganization();
    var list = document.getElementById("organization-chat-messages");
    if (list) list.scrollTop = list.scrollHeight;
  };
  window.appendOrganizationChatMessage = function (message) {
    if (!message || organizationMessages.some(function (entry) { return Number(entry.id) === Number(message.id); })) return;
    organizationMessages.push(message);
    organizationMessages = organizationMessages.slice(-Math.max(1, Number(organizationChatSettings.historyLimit) || 40));
    renderOrganization();
    var list = document.getElementById("organization-chat-messages");
    if (list) list.scrollTop = list.scrollHeight;
  };
  window.updateOrganizationTreasury = function (data) {
    data = data || {};
    organizationTreasury = {
      balanceCents: Number(data.balanceCents) || 0,
      transactions: Array.isArray(data.transactions) ? data.transactions : [],
      canWithdraw: data.canWithdraw === true,
    };
    renderOrganization();
  };
  window.updateOrganizationRoster = function (data) {
    data = data || {};
    organizationRoster = {
      members: Array.isArray(data.members) ? data.members : [],
      canManage: data.canManage === true,
    };
    renderOrganization();
  };
  window.updateOrganizationFleet = function (data) {
    data = data || {};
    organizationFleet = {
      vehicles: Array.isArray(data.vehicles) ? data.vehicles : [],
      availableVehicles: Array.isArray(data.availableVehicles) ? data.availableVehicles : [],
      canManage: data.canManage === true,
    };
    renderOrganization();
  };
  window.assignOrganizationVehicle = function () {
    var select = document.getElementById("organization-fleet-vehicle");
    var vehicleId = Number(select && select.value) || 0;
    if (!vehicleId) {
      window.notify("Wybierz pojazd z listy.", "error");
      return;
    }
    send("assignOrganizationVehicle", vehicleId);
  };
  window.transferOrganizationTreasury = function (direction) {
    if (direction !== "deposit" && direction !== "withdraw") return;
    var input = document.getElementById("organization-treasury-amount");
    var amountCents = Math.round((Number(input && input.value) || 0) * 100);
    if (amountCents < 1) {
      window.notify("Wpisz poprawną kwotę.", "error");
      return;
    }
    send("transferOrganizationTreasury", direction + "|" + amountCents);
    input.value = "";
  };
  window.sendOrganizationChat = function () {
    var input = document.getElementById("organization-chat-input");
    var message = input ? input.value.trim() : "";
    if (!message) return;
    if (message.length > Number(organizationChatSettings.maxLength)) {
      window.notify("Wiadomość jest za długa.", "error");
      return;
    }
    send("sendOrganizationChatMessage", message);
    input.value = "";
  };
  function renderPlayerPanel() {
    if (!player) return;
    document.getElementById("player-panel-name").textContent =
      player.username || "Twoja postać";
    document.getElementById("panel-cash").textContent = cash(player.moneyCents);
    document.getElementById("panel-bank").textContent = cash(
      player.bankCents || world.bankCents,
    );
    document.getElementById("panel-level").textContent = player.level || 1;
    document.getElementById("panel-experience").textContent =
      (player.experience || 0) + " XP";
    document.getElementById("panel-faction").textContent =
      factions[player.faction] || "Cywil";
    document.getElementById("panel-vehicles").textContent =
      (player.vehicles || []).length;
    document.getElementById("panel-license").textContent =
      player.licenses && player.licenses.B ? "Posiadane" : "Brak";
  }
  window.navigate = function (page) {
    if (page === "admin" && (!player || Number(player.adminRank) < 1)) {
      page = "overview";
    }
    document.querySelectorAll(".page").forEach(function (e) {
      e.classList.add("hidden");
    });
    var target = document.getElementById("page-" + page);
    if (target) target.classList.remove("hidden");
    renderVisibleProfileViews();
    document.querySelectorAll(".nav").forEach(function (e) {
      e.classList.toggle("active", e.dataset.page === page);
    });
    if (page === "jobs" || page === "skills") send("refreshJobRecords");
    if (page === "activityHub") {
      send("refreshActivities");
      send("refreshJobRecords");
      send("refreshDailyContracts");
      send("refreshCityProjects");
      send("refreshPlayerEvents");
      send("refreshBusinesses");
    }
    if (page === "vehicles") send("requestVehicleServiceHistory");
    if (page === "activities") send("refreshActivities");
    if (page === "farming") send("refreshFarming");
    if (page === "achievements") send("refreshAchievements");
    if (page === "dailyContracts") send("refreshDailyContracts");
    if (page === "cityProjects") send("refreshCityProjects");
    if (page === "crime") send("refreshCrimeStatus");
    if (page === "admin" && player && Number(player.adminRank) >= 2) send("adminFactionData");
    if (page === "dispatch") send("refreshDispatch");
    if (page === "factions") {
      send("refreshFireIncidents");
      send("refreshFactionTargets");
      send("refreshFactionService");
    }
    if (page === "parking") send("requestParkingPanel");
    if (page === "bank") {
      send("refreshBankTransactions");
      send("refreshBankSavings");
    }
    if (page === "organization") send("refreshOrganizationInvites");
    if (page === "organization") send("refreshOrganizationChat");
    if (page === "organization") send("requestOrganizationFleet");
    if (page === "playerEvents") send("refreshPlayerEvents");
    if (page === "suggestions") send("refreshCommunitySuggestions");
    if (page === "businesses") send("refreshBusinesses");
    if (page === "phone") send("openPhone");
    if (page === "law") send("refreshWanted");
  };
  window.updateLaw = function (rows) {
    var suspects = Array.isArray(rows) ? rows : [];
    document.getElementById("law-list").innerHTML = suspects.length
      ? suspects.map(function (suspect) {
          var stars = Math.max(0, Number(suspect.wanted_level) || 0);
          return '<article class="job-card"><div class="eyebrow">' + stars + ' / 5 GWIAZDEK</div><h3>' +
            esc(suspect.username) + '</h3><p>' + esc(suspect.last_crime || "Brak opisu") +
            '</p><div class="job-meta"><span>' + (suspect.online ? "Online" : "Offline") +
            '</span><span>' + "★".repeat(stars) + '</span></div><button class="secondary" ' +
            (suspect.online ? 'onclick="send(&quot;setWaypointToPlayer&quot;,&quot;' + esc(suspect.username) + '&quot;)"' : "disabled") +
            '>Pokaż na radarze</button></article>';
        }).join("")
      : '<article class="help-card"><p>Brak aktywnych poszukiwań.</p></article>';
  };
  window.updatePhone = function (data) {
    data = data || {};
    document.getElementById("phone-number").textContent = data.number || "Brak numeru";
    document.getElementById("phone-fee").textContent = cash(data.smsFee || 0);
    var contacts = Array.isArray(data.contacts) ? data.contacts : [];
    var blocked = Array.isArray(data.blockedNumbers) ? data.blockedNumbers : [];
    phoneContactsByNumber = Object.create(null);
    contacts.forEach(function (contact) {
      phoneContactsByNumber[String(contact.phone_number)] = String(contact.contact_name || "");
    });
    document.getElementById("phone-contacts-list").innerHTML = contacts.length
      ? contacts.map(function (contact) {
          var number = String(contact.phone_number || "");
          return '<article class="phone-contact"><div><strong>' + esc(contact.contact_name) +
            '</strong><small>' + esc(number) + '</small></div><div class="phone-contact-actions">' +
            '<button class="secondary" onclick="usePhoneContact(\'' + number + '\')">SMS</button>' +
            '<button class="secondary" onclick="send(\'blockPhoneNumber\',\'' + number + '\')">Blokuj</button>' +
            '<button class="danger" onclick="send(\'deletePhoneContact\',\'' + number + '\')">Usuń</button></div></article>';
        }).join("")
      : '<div class="item-row"><strong>Nie zapisano jeszcze kontaktów.</strong></div>';
    document.getElementById("phone-blocked-list").innerHTML = blocked.length
      ? blocked.map(function (entry) {
          var number = String(entry.phone_number || "");
          return '<article class="phone-contact"><strong>' + esc(number) +
            '</strong><button class="secondary" onclick="send(\'unblockPhoneNumber\',\'' + number + '\')">Odblokuj</button></article>';
        }).join("")
      : '<div class="item-row"><strong>Brak zablokowanych numerów.</strong></div>';
    var messages = Array.isArray(data.messages) ? data.messages : [];
    document.getElementById("phone-messages").innerHTML = messages.length
      ? messages.map(function (message) {
          var outgoing = message.outgoing === true || Number(message.outgoing) === 1;
          var other = outgoing ? message.receiver_number : message.sender_number;
          var name = outgoing ? message.receiver_name : message.sender_name;
          var number = String(other || "");
          var label = phoneContactsByNumber[number] || name || "gracza";
          var actions = number && number !== String(data.number || "")
            ? '<div class="phone-message-actions">' +
              '<button class="secondary" onclick="prefillPhoneContact(\'' + number + '\')">Zapisz kontakt</button>' +
              '<button class="secondary" onclick="send(\'blockPhoneNumber\',\'' + number + '\')">Blokuj numer</button></div>'
            : "";
          return '<article class="phone-message ' + (outgoing ? "outgoing" : "incoming") + '"><div><strong>' +
            (outgoing ? "Do " : "Od ") + esc(label) + " (" + esc(number || "brak numeru") +
            ')</strong><small>' + esc(message.sent_at || "") + '</small></div><p>' + esc(message.message) + actions + "</article>";
        }).join("")
      : '<article class="help-card"><p>Nie masz jeszcze wiadomości SMS.</p></article>';
  };
  window.updateBankTransactions = function (rows) {
    var list = document.getElementById("bank-transactions");
    if (!list) return;
    rows = Array.isArray(rows) ? rows : [];
    list.innerHTML = rows.length
      ? rows.map(function (entry) {
          var type = String(entry.transaction_type || "");
          var incoming = type === "deposit" || type === "transfer_in" || type === "rent_income" || type === "savings_refund";
          var cents = Math.round((Number(entry.amount) || 0) * 100);
          var typeLabels = {
            deposit: "Wpłata",
            withdraw: "Wypłata",
            transfer_in: "Przelew przychodzący",
            transfer_out: "Przelew wychodzący",
            rent_income: "Czynsz",
            savings_refund: "Zwrot oszczędności",
            savings_contribution: "Wpłata na cel",
          };
          return '<article class="bank-transaction"><div><strong>' +
            esc(typeLabels[type] || "Operacja") + '</strong><small>' +
            esc(entry.description || "") + ' · ' + esc(entry.created_at || "") + '</small></div><b class="' +
            (incoming ? "incoming" : "outgoing") + '">' + (incoming ? "+" : "−") + cash(cents) + '</b></article>';
        }).join("")
      : '<div class="item-row"><strong>Brak zapisanych operacji bankowych.</strong></div>';
  };
  window.updateBankSavings = function (data) {
    var goalsList = document.getElementById("bank-savings-goals");
    var contributionsList = document.getElementById("bank-savings-contributions");
    if (!goalsList || !contributionsList) return;
    var goals = Array.isArray(data && data.goals) ? data.goals : [];
    var contributions = Array.isArray(data && data.contributions) ? data.contributions : [];
    goalsList.innerHTML = goals.length
      ? goals.map(function (goal) {
          var id = Number(goal.id) || 0;
          var target = Math.max(0, Math.round((Number(goal.target_amount) || 0) * 100));
          var saved = Math.max(0, Math.round((Number(goal.saved_amount) || 0) * 100));
          var percent = target ? Math.min(100, Math.round(saved / target * 100)) : 0;
          var completed = goal.status === "completed";
          var closed = goal.status === "cancelled";
          return '<article class="bank-savings-goal"><div class="section-heading"><div><h4>' + esc(goal.title) +
            '</h4><p class="muted">' + cash(saved) + ' / ' + cash(target) + (completed ? ' · ukończony' : closed ? ' · zamknięty' : '') +
            '</p></div></div><div class="achievement-progress"><span style="width:' + percent + '%"></span></div>' +
            (completed || closed ? '' : '<div class="bank-savings-contribute"><input id="savings-amount-' + id +
              '" type="number" min="1" step="0.01" placeholder="Wpłata w zł"><button class="secondary" onclick="contributeToSavings(' +
              id + ')">Wpłać</button><button class="danger" onclick="cancelSavingsGoal(' + id + ')">Zamknij i zwróć</button></div>') + '</article>';
        }).join("")
      : '<div class="item-row"><strong>Nie utworzono jeszcze celu oszczędnościowego.</strong></div>';
    contributionsList.innerHTML = contributions.length
      ? contributions.map(function (entry) {
          var cents = Math.round((Number(entry.amount) || 0) * 100);
          return '<article class="bank-transaction"><div><strong>' + esc(entry.title || "Cel oszczędnościowy") +
            '</strong><small>' + esc(entry.created_at || "") + '</small></div><b class="outgoing">−' + cash(cents) + '</b></article>';
        }).join("")
      : '<div class="item-row"><strong>Brak wpłat na cele.</strong></div>';
  };
  window.createBankSavingsGoal = function () {
    var title = document.getElementById("bank-savings-title").value.trim();
    var target = Math.round((Number(document.getElementById("bank-savings-target").value) || 0) * 100);
    if (!title || target < 10000) {
      window.notify("Podaj nazwę i cel o wartości co najmniej 100 zł.", "error");
      return;
    }
    send("createBankSavingsGoal", title + "|" + target);
    document.getElementById("bank-savings-title").value = "";
    document.getElementById("bank-savings-target").value = "";
  };
  window.contributeToSavings = function (goalId) {
    var input = document.getElementById("savings-amount-" + Number(goalId));
    var cents = Math.round((Number(input && input.value) || 0) * 100);
    if (cents < 100) {
      window.notify("Wpłata musi wynosić co najmniej 1 zł.", "error");
      return;
    }
    send("contributeBankSavingsGoal", Number(goalId) + "|" + cents);
  };
  window.cancelSavingsGoal = function (goalId) {
    send("cancelBankSavingsGoal", Number(goalId));
  };
  window.usePhoneContact = function (number) {
    document.getElementById("sms-recipient").value = String(number || "");
    document.getElementById("sms-recipient").focus();
  };
  window.prefillPhoneContact = function (number) {
    document.getElementById("phone-contact-number").value = String(number || "");
    document.getElementById("phone-contact-name").value = phoneContactsByNumber[String(number)] || "";
    document.getElementById("phone-contact-name").focus();
  };
  window.savePhoneContactFromUi = function () {
    var number = document.getElementById("phone-contact-number").value.trim();
    var name = document.getElementById("phone-contact-name").value.trim();
    if (!number || !name) {
      window.notify("Podaj numer telefonu i nazwę kontaktu.", "error");
      return;
    }
    send("savePhoneContact", number + "|" + name);
  };
  window.sendSms = function () {
    var number = document.getElementById("sms-recipient").value.trim();
    var message = document.getElementById("sms-message").value.trim();
    var numberPattern = new RegExp("^\\d{" + phoneSettings.numberDigits + "}$");
    if (!numberPattern.test(number) || !message || message.length > phoneSettings.maxMessageLength) {
      window.notify("Wpisz " + phoneSettings.numberDigits + "-cyfrowy numer i wiadomość do " + phoneSettings.maxMessageLength + " znaków.", "error");
      return;
    }
    send("sendSms", number + "|" + message);
    document.getElementById("sms-message").value = "";
  };
  window.updateActivities = function (data) {
    activities = data || {};
    if (isPageVisible("activityHub")) renderActivityHub();
    var dailyReady = activities.dailyReady === true;
    document.getElementById("daily-streak").textContent =
      "Seria: " + (Number(activities.dailyStreak) || 0) + " dni";
    document.getElementById("daily-status").textContent = dailyReady
      ? "Dostępna"
      : "Odebrana dzisiaj";
    document.getElementById("daily-claim").disabled = !dailyReady;
    document.getElementById("daily-claim").textContent = dailyReady
      ? "Odbierz nagrodę"
      : "Wróć jutro";
    document.getElementById("fishing-skill").textContent =
      "Umiejętność: " + (Number(activities.fishingSkill) || 0) + "/100";
    document.getElementById("fish-count").textContent =
      "Ryby: " + (Number(activities.fishCount) || 0) +
      " · rzadkie: " + (Number(activities.rareFishCount) || 0);
    var inventory = (player && player.inventory) || {};
    document.getElementById("craft-wood").textContent = Number(inventory.drewno) || 0;
    document.getElementById("craft-ore").textContent = Number(inventory.ruda) || 0;
  };
  window.updateFarming = function (data) {
    data = data || {};
    var ownedPlotCount = Math.max(0, Number(data.ownedPlotCount) || 0);
    var maximumLeasedPlotsPerAccount = Math.max(1, Number(data.maximumLeasedPlotsPerAccount) || 2);
    var atPlotLimit = ownedPlotCount >= maximumLeasedPlotsPerAccount;
    var cropList = Array.isArray(data.crops) ? data.crops : [];
    var plots = Array.isArray(data.plots) ? data.plots : [];
    var contracts = Array.isArray(data.contracts) ? data.contracts : [];
    var machines = Array.isArray(data.machines) ? data.machines : [];
    var buildings = Array.isArray(data.buildings) ? data.buildings : [];
    var productionQueue = Array.isArray(data.productionQueue) ? data.productionQueue : [];
    var products = Array.isArray(data.products) ? data.products : [];
    var productOrders = Array.isArray(data.productOrders) ? data.productOrders : [];
    var cooperativeOrders = Array.isArray(data.cooperativeOrders) ? data.cooperativeOrders : [];
    var cooperativeProductOrders = Array.isArray(data.cooperativeProductOrders) ? data.cooperativeProductOrders : [];
    var livestock = Array.isArray(data.livestock) ? data.livestock : [];
    var animalMarketListings = Array.isArray(data.animalMarketListings) ? data.animalMarketListings : [];
    var animalMarketPage = Math.max(0, Number(data.animalMarketPage) || 0);
    var animalMarketPageCount = Math.max(1, Number(data.animalMarketPageCount) || 1);
    var animalMarketTotal = Math.max(0, Number(data.animalMarketTotal) || 0);
    var workerPostings = Array.isArray(data.workerPostings) ? data.workerPostings : [];
    var workerApplications = Array.isArray(data.workerApplications) ? data.workerApplications : [];
    var workerPostingPage = Math.max(0, Number(data.workerPostingPage) || 0);
    var workerPostingPageCount = Math.max(1, Number(data.workerPostingPageCount) || 1);
    var workerPostingTotal = Math.max(0, Number(data.workerPostingTotal) || 0);
    var treeTypes = Array.isArray(data.treeTypes) ? data.treeTypes : [];
    var marketListings = Array.isArray(data.marketListings) ? data.marketListings : [];
    var marketPage = Math.max(0, Number(data.marketPage) || 0);
    var marketPageCount = Math.max(1, Number(data.marketPageCount) || 1);
    var marketTotal = Math.max(0, Number(data.marketTotal) || 0);
    window.farmPlots = plots;
    window.currentFarmingData = data;
    var plotPageSize = 12;
    var plotPageCount = Math.max(1, Math.ceil(plots.length / plotPageSize));
    window.farmPlotPage = Math.max(0, Math.min(plotPageCount - 1, Number(window.farmPlotPage) || 0));
    var visiblePlots = plots.slice(window.farmPlotPage * plotPageSize, (window.farmPlotPage + 1) * plotPageSize);
    function duration(seconds) {
      seconds = Math.max(0, Number(seconds) || 0);
      var hours = Math.floor(seconds / 3600);
      var minutes = Math.ceil((seconds % 3600) / 60);
      return hours ? hours + " godz. " + minutes + " min" : minutes + " min";
    }
    document.getElementById("farm-weather").innerHTML =
      '<span>Region: ' + esc(data.region || "farma") + '</span><span>Pora roku: ' + esc(data.season || "-") +
      '</span><span>Pogoda: ' + esc(data.weather || "-") + ' · opady ' + Number(data.precipitation || 0) + '%</span><span>Prognoza: ' + esc(data.forecast || "-") + '</span>';
    document.getElementById("farm-crops").innerHTML = cropList.map(function (crop) {
      var key = esc(crop.key);
      var basePrice = Number(crop.basePriceCents) || 0;
      var marketDelta = basePrice > 0 ? Math.round((Number(crop.marketPriceCents) / basePrice - 1) * 100) : 0;
      var marketLow = Number(crop.marketLow24hCents) || Number(crop.marketPriceCents) || 0;
      var marketHigh = Number(crop.marketHigh24hCents) || Number(crop.marketPriceCents) || 0;
      var dailyDelta = Number(crop.marketChange24hPercent) || 0;
      var baseTrend = marketDelta > 0 ? '+' + marketDelta + '% vs baza' : marketDelta < 0 ? marketDelta + '% vs baza' : 'cena bazowa';
      var dailyTrend = dailyDelta > 0 ? '+' + dailyDelta + '%' : dailyDelta < 0 ? dailyDelta + '%' : '0%';
      var marketTrend = baseTrend + ' · 24h ' + cash(marketLow) + '–' + cash(marketHigh) + ' (' + dailyTrend + ')';
      var masteryLevel = Math.max(1, Number(crop.masteryLevel) || 1);
      var masteryQuality = Number(crop.masteryHarvestCount) > 0 ? ' | srednia jakosc ' + Number(crop.masteryAverageQuality) + '%' : '';
      return '<article class="business-stock-row"><div><strong>' + esc(crop.name) + '</strong><small>' + marketTrend + '</small><small>Mistrzostwo ' + masteryLevel + '/20 | +' + (masteryLevel - 1) + '% plonu | zbiory ' + Number(crop.masteryHarvestCount) + masteryQuality + '</small><small>' +
        cash(crop.seedPriceCents) + ' / paczka · skup ' + cash(crop.marketPriceCents) + '/szt. · wzrost ' + duration(crop.growthSeconds) +
        '</small><small>Nasiona: ' + Number(crop.seedQuantity) + ' · sezon: ' + (crop.plantable ? Number(crop.seasonYieldPercent) + '% plonu' : 'poza sezonem') + '</small></div>' +
        '<button class="secondary" onclick="farmAction(\'buyFarmSeeds\',{cropKey:\'' + key + '\',quantity:1})">Kup nasiona</button></article>';
    }).join("") || '<p class="muted">Brak aktywnych upraw.</p>';
    document.getElementById("farm-storage").innerHTML = cropList.map(function (crop) {
      if (Number(crop.storedQuantity) < 1) return "";
      return '<article class="business-stock-row"><span>' + esc(crop.name) + ' · ' + Number(crop.storedQuantity) + ' szt.</span>' +
        '<button class="primary" onclick="farmAction(\'sellFarmStorage\',{cropKey:\'' + esc(crop.key) + '\',quantity:' + Number(crop.storedQuantity) + '})">Sprzedaj za ' + cash(crop.marketPriceCents * crop.storedQuantity * (Number(data.cropRewardMultiplier) || 1)) + '</button></article>';
    }).join("") || '<p class="muted">Magazyn farmy jest pusty.</p>';
    var silo = data.storage || { capacity: 600, used: 0, level: 1 };
    var siloCapacity = Math.max(1, Number(silo.capacity) || 600);
    var siloUsed = Math.max(0, Number(silo.used) || 0);
    var siloLevel = Number(silo.level) || 1;
    document.getElementById("farm-silo").innerHTML = '<article class="business-stock-row"><span><strong>Silos · poziom ' + siloLevel + '</strong>' +
      '<small>Plony: ' + siloUsed + ' / ' + siloCapacity + ' miejsc' + (siloUsed > siloCapacity ? ' · przepełniony' : '') + '</small></span>' +
      (siloLevel < 10 ? '<button class="secondary" onclick="farmAction(\'upgradeFarmStorage\',{})">Rozbuduj +150 · ' + cash(75000 * siloLevel) + '</button>' : '<span class="muted">Maksymalny poziom</span>') + '</article>';
    document.getElementById("farm-machines").innerHTML = machines.map(function (machine) {
      var controls = machine.owned
        ? '<strong>Stan: ' + Number(machine.condition) + '%</strong><small>Ulepszenie ' + Number(machine.upgradeLevel) + '/' + Number(machine.maximumUpgradeLevel) + ' · Paliwo: ' + Math.max(0, Number(machine.fuelLiters) || 0).toFixed(1) + ' / ' + (Number(machine.fuelCapacity) || 60) + ' l - tankowanie na stacji paliw</small>' +
          (machine.spawned
            ? '<button class="secondary" onclick="farmAction(\'storeFarmVehicle\',{vehicleKey:\'' + esc(machine.key) + '\'})">Odstaw</button>'
            : '<button class="primary" onclick="farmAction(\'spawnFarmVehicle\',{vehicleKey:\'' + esc(machine.key) + '\'})">Wyciagnij</button>') +
          (Number(machine.condition) < 100 ? '<button class="secondary" onclick="farmAction(\'repairFarmMachine\',{vehicleKey:\'' + esc(machine.key) + '\'})">Napraw</button>' : '') +
          (Number(machine.upgradeLevel) < Number(machine.maximumUpgradeLevel) ? '<button class="secondary" ' + (Number(machine.upgradeSkillLevel) < Number(machine.upgradeLevel) ? 'disabled' : '') + ' onclick="farmAction(\'upgradeFarmVehicle\',{vehicleKey:\'' + esc(machine.key) + '\'})">Ulepsz do poz. ' + (Number(machine.upgradeLevel) + 1) + ' · ' + cash(machine.upgradePriceCents) + '</button>' : '<small>Maksymalny poziom maszyny</small>')
        : '<button class="primary" ' + (Number(data.playerLevel) < Number(machine.minimumLevel) ? 'disabled' : '') +
          ' onclick="farmAction(\'buyFarmVehicle\',{vehicleKey:\'' + esc(machine.key) + '\'})">Kup za ' + cash(machine.priceCents) + ' · poziom ' + Number(machine.minimumLevel) + '</button>';
      return '<article class="business-stock-row"><div><strong>' + esc(machine.name) + '</strong><small>' + esc(machine.description || '') + '</small></div>' + controls + '</article>';
    }).join("") || '<p class="muted">Brak maszyn gospodarstwa.</p>';
    var buildingRecipes = {};
    products.forEach(function (product) {
      buildingRecipes[product.buildingKey] = buildingRecipes[product.buildingKey] || [];
      buildingRecipes[product.buildingKey].push(product);
    });
    document.getElementById("farm-buildings").innerHTML = buildings.map(function (building) {
      var actions = building.owned
        ? '<p class="muted">Poziom ' + Number(building.level) + ' · miejsca: ' + Number(building.slots) + ' · zajęte: ' + Number(building.activeJobs) + '</p>' +
          '<button class="secondary" onclick="farmAction(\'upgradeFarmBuilding\',{buildingKey:\'' + esc(building.key) + '\'})">Dodaj miejsce · ' + cash(building.upgradePriceCents) + '</button>'
        : '<p class="muted">Od poziomu ' + Number(building.minimumLevel) + '</p><button class="primary" ' + (Number(data.playerLevel) < Number(building.minimumLevel) ? 'disabled' : '') +
          ' onclick="farmAction(\'buyFarmBuilding\',{buildingKey:\'' + esc(building.key) + '\'})">Kup · ' + cash(building.priceCents) + '</button>';
      if (building.key === "greenhouse") {
        var greenhouseLevel = Number(building.level) || 1;
        actions = building.owned
          ? '<p class="muted">' + esc(building.description || "Uprawa poza sezonem") + ' Plon poza sezonem: ' + Math.min(83, 15 + greenhouseLevel * 17) + '%.</p>' +
            '<button class="secondary" onclick="farmAction(\'upgradeFarmBuilding\',{buildingKey:\'greenhouse\'})">Ulepsz szklarnie Â· ' + cash(building.upgradePriceCents) + '</button>'
          : '<p class="muted">' + esc(building.description || "Uprawa poza sezonem") + ' Od poziomu ' + Number(building.minimumLevel) + '.</p>' +
            '<button class="primary" ' + (Number(data.playerLevel) < Number(building.minimumLevel) ? 'disabled' : '') +
            ' onclick="farmAction(\'buyFarmBuilding\',{buildingKey:\'greenhouse\'})">Kup szklarnie Â· ' + cash(building.priceCents) + '</button>';
      }
      var recipes = (buildingRecipes[building.key] || []).map(function (product) {
        var crop = cropList.find(function (entry) { return entry.key === product.inputCropKey; });
        var recipeIngredientsLabel = Array.isArray(product.ingredients) && product.ingredients.length
          ? product.ingredients.map(function (ingredient) { return Number(ingredient.quantity) + ' × ' + esc(ingredient.label || ingredient.itemName); }).join(' + ')
          : Number(product.inputQuantity) + ' x ' + esc(crop ? crop.name : product.inputItem);
        var skillBonus = Math.min(9, Math.floor(Math.max(0, Number(building.skillLevel) - 1) / 5));
        var speedBonus = Math.min(18, Number(building.masteryLevel) * 3 + skillBonus);
        var baseSeconds = Number(product.baseProductionSeconds) || Number(product.productionSeconds) || 15;
        product.baseProductionSeconds = baseSeconds;
        var effectiveSeconds = Math.max(15, Math.floor(baseSeconds * (1 - speedBonus / 100)));
        product.productionSeconds = effectiveSeconds;
        return '<div class="business-stock-row"><span>' + esc(product.name) + '<small>' + recipeIngredientsLabel + ' → ' +
          Number(product.outputQuantity) + ' · ' + duration(product.productionSeconds) + '</small></span><button class="secondary" onclick="farmAction(\'startFarmProduction\',{productKey:\'' + esc(product.key) + '\'})">Uruchom</button></div>';
      }).join("");
      var masteryLevel = Number(building.masteryLevel) || 0;
      var masteryThresholds = [3600, 18000, 72000];
      var masteryTarget = masteryThresholds[masteryLevel] || 72000;
      var masteryText = building.owned
        ? '<p class="muted">Mistrzostwo ' + masteryLevel + '/3 · specjalizacja ' + Number(building.skillLevel || 1) + ' · czas do -18% · ' + Math.floor((Number(building.masterySeconds) || 0) / 3600) + '/' + Math.floor(masteryTarget / 3600) + ' godz. · ukończone zlecenia: ' + Number(building.completedJobs) + '</p>'
        : '';
      if (building.key === "greenhouse") masteryText = "";
      return '<article class="help-card"><div class="eyebrow">' + (building.key === "greenhouse" ? "UPRAWA CAŁOROCZNA" : "BUDYNEK PRODUKCYJNY") +
        '</div><h3>' + esc(building.name) + '</h3>' + actions + masteryText + recipes + '</article>';
    }).join("") || '<p class="muted">Brak dostępnych budynków.</p>';
    document.getElementById("farm-livestock").innerHTML = livestock.map(function (building) {
      var key = esc(building.key);
      var crop = cropList.find(function (entry) { return entry.key === building.feedCrop; });
      var feedProduct = products.find(function (entry) { return entry.outputItem === building.feedItem; });
      var availableFeed = crop ? Math.min(Number(crop.inventoryQuantity) || 0, Number(crop.storedQuantity) || 0) : Number(feedProduct && feedProduct.inventoryAmount) || 0;
      var controls;
      if (!building.owned) {
        controls = '<p class="muted">Od poziomu ' + Number(building.minimumLevel) + '</p><button class="primary" ' +
          (Number(data.playerLevel) < Number(building.minimumLevel) ? 'disabled' : '') +
          ' onclick="farmAction(\'buyLivestockBuilding\',{buildingKey:\'' + key + '\'})">Kup budynek · ' + cash(building.priceCents) + '</button>';
      } else {
        var full = Number(building.animalCount) + Number(building.reservedAnimalSlots || 0) >= Number(building.capacity);
        var animalStatusNames = { hungry: "Glodne", producing: "W produkcji", ready: "Produkt gotowy", breeding: "W rozrodzie" };
        var animalRows = (building.animals || []).map(function (animal) {
          var canSell = animal.status === "hungry" && !animal.breedingLocked;
          var saleButton = canSell
            ? '<button class="secondary" onclick="if(confirm(\'Sprzedac to zwierze za ' + cash(animal.refundCents) + '?\'))farmAction(\'sellFarmAnimal\',{animalId:' + Number(animal.id) + '})">Sprzedaj · ' + cash(animal.refundCents) + '</button>'
            : '<small class="muted">' + (animal.breedingLocked || animal.status === "breeding" ? "Zwierze bierze udzial w rozrodzie" : animal.status === "hungry" ? "Zwierze jest zarezerwowane" : "Odbierz produkt przed sprzedaza") + '</small>';
          var marketSaleForm = canSell
            ? '<label>Cena gracza <input id="farm-animal-price-' + Number(animal.id) + '" type="number" min="' + (Number(animal.marketMinCents) / 100).toFixed(2) +
              '" max="' + (Number(animal.marketMaxCents) / 100).toFixed(2) + '" step="0.01" value="' + (Number(animal.marketSuggestedCents) / 100).toFixed(2) + '" /></label>' +
          '<button class="secondary" onclick="listFarmAnimalOnMarket(' + Number(animal.id) + ')">Wystaw na gieldzie</button>' : '';
          return '<article class="business-stock-row"><span><strong>' + esc(animal.name) + ' #' + Number(animal.id) + '</strong><small>' +
            (animal.sex === "male" ? "Samiec" : "Samica") + ' · ' + (animalStatusNames[animal.status] || esc(animal.status)) +
            ' · w hodowli: ' + duration(Number(animal.ageHours) * 3600) + (animal.breedingEligible ? ' · dojrzale do rozrodu' : '') +
            '</small></span>' + saleButton + marketSaleForm + '</article>';
        }).join("");
        var buyAction = '<button class="secondary" ' + (full ? 'disabled' : '') +
          ' onclick="farmAction(\'buyFarmAnimal\',{animalKey:\'' + esc(building.animalKey) + '\'})">Kup ' + esc(building.animalName) + '</button>';
        var feedAction = '<button class="secondary" ' + (Number(building.hungryCount) < 1 || availableFeed < Number(building.hungryCount) * Number(building.feedQuantity) ? 'disabled' : '') +
          ' onclick="farmAction(\'feedFarmAnimals\',{buildingKey:\'' + key + '\'})">Nakarm głodne · ' + Number(building.hungryCount) * Number(building.feedQuantity) + ' ' + esc(feedProduct ? feedProduct.name : crop ? crop.name : building.feedItem) + '</button>';
        var collectAction = '<button class="primary" ' + (Number(building.readyCount) < 1 ? 'disabled' : '') +
          ' onclick="farmAction(\'collectFarmAnimals\',{buildingKey:\'' + key + '\'})">Odbierz ' + Number(building.readyCount) + ' · ' + esc(building.productName) + '</button>';
        var animalBreedingAction = "";
        var breeding = building.breeding;
        if (breeding) {
          var malesReady = (building.animals || []).filter(function (animal) { return animal.sex === "male" && animal.breedingEligible; }).length;
          var femalesReady = (building.animals || []).filter(function (animal) { return animal.sex === "female" && animal.breedingEligible; }).length;
          var breedingFeedAvailable = false;
          if (breeding.feedCrop) {
            var breedingCrop = cropList.find(function (entry) { return entry.key === breeding.feedCrop; });
            breedingFeedAvailable = breedingCrop && Number(breedingCrop.inventoryQuantity) >= Number(breeding.feedQuantity) &&
              Number(breedingCrop.storedQuantity) >= Number(breeding.feedQuantity);
          } else {
            var breedingFeed = products.find(function (entry) { return entry.outputItem === breeding.feedItem; });
            breedingFeedAvailable = breedingFeed && Number(breedingFeed.inventoryAmount) >= Number(breeding.feedQuantity);
          }
          if (breeding.status === "pending") {
            animalBreedingAction = '<p class="muted">Serwer zatwierdza pasze i oplate za rozrod. Odswiez panel za chwile.</p>';
          } else if (breeding.status === "gestating") {
            animalBreedingAction = '<p class="muted">Rozrod trwa; odbior mlodego za ' + duration(breeding.remainingSeconds) + '.</p>';
          } else if (breeding.status === "collecting") {
            animalBreedingAction = '<p class="muted">Serwer rozlicza odbior potomstwa. Odswiez panel za chwile.</p>';
          } else if (breeding.status === "ready") {
            animalBreedingAction = '<button class="primary" onclick="farmAction(\'collectFarmAnimalBreeding\',{buildingKey:\'' + key + '\'})">Odbierz mlode zwierze</button>';
          } else {
            var canStartBreeding = malesReady > 0 && femalesReady > 0 && !full && breedingFeedAvailable;
            animalBreedingAction = '<p class="muted">Rozrod: dojrzaly samiec i samica, ' + Number(breeding.feedQuantity) + ' ' +
              esc(breeding.feedItem) + ' oraz oplata ' + cash(breeding.costCents) + '. Czas: ' + duration(breeding.gestationSeconds) +
              '. Dojrzewanie: ' + duration(breeding.maturitySeconds) + '.</p><button class="secondary" ' + (canStartBreeding ? '' : 'disabled') +
              ' onclick="farmAction(\'startFarmAnimalBreeding\',{buildingKey:\'' + key + '\'})">Rozpocznij rozrod</button>';
          }
        }
        controls = '<p class="muted">Poziom ' + Number(building.level) + ' · zwierzęta ' + Number(building.animalCount) + '/' + Number(building.capacity) +
          ' · głodne ' + Number(building.hungryCount) + ' · w produkcji ' + Number(building.producingCount) + ' · gotowe ' + Number(building.readyCount) +
          ' · w rozrodzie ' + Number(building.breedingCount || 0) + '</p>' +
          '<p class="muted">' + esc(building.animalName) + ' · ' + esc(building.productName) + ' co ' + duration(building.productionSeconds) +
          ' · pasza: ' + (feedProduct ? esc(feedProduct.name) + ' · ' + availableFeed + ' w ekwipunku' : crop ? Number(crop.inventoryQuantity) + ' w ekwipunku / ' + Number(crop.storedQuantity) + ' w magazynie' : 'brak paszy') + '</p>' +
          buyAction + feedAction + collectAction + animalBreedingAction + animalRows +
          '<button class="secondary" ' + (Number(building.capacity) >= 12 ? 'disabled' : '') +
          ' onclick="farmAction(\'upgradeLivestockBuilding\',{buildingKey:\'' + key + '\'})">Rozbuduj pojemność · ' + cash(building.upgradePriceCents) + '</button>';
      }
      return '<article class="help-card"><div class="eyebrow">HODOWLA · PRODUKCJA ROLNA</div><h3>' + esc(building.name) + '</h3>' + controls + '</article>';
    }).join("") || '<p class="muted">Brak budynków hodowlanych.</p>';
    document.getElementById("farm-orchard").innerHTML = treeTypes.map(function (tree) {
      var owned = Number(tree.saplingQuantity) || 0;
      return '<article class="help-card"><div class="eyebrow">SAD · POZIOM ' + Number(tree.minimumLevel) + '+</div><h3>' + esc(tree.name) + '</h3>' +
        '<p class="muted">Pierwszy zbiór za ' + duration(tree.growthSeconds) + ' · kolejne co ' + duration(tree.regrowSeconds) +
        ' · ' + Number(tree.harvestCycles) + ' zbiory po ' + Number(tree.yield) + ' szt. ' + esc(tree.fruitName) + '</p>' +
        '<p class="muted">Sadzonki w ekwipunku: ' + owned + '</p><button class="primary" ' +
        (Number(data.playerLevel) < Number(tree.minimumLevel) ? 'disabled' : '') +
        ' onclick="farmAction(\'buyFarmSapling\',{treeKey:\'' + esc(tree.key) + '\'})">Kup sadzonke · ' + cash(tree.saplingPriceCents) + '</button></article>';
    }).join("") || '<p class="muted">Brak odmian drzew owocowych.</p>';
    document.getElementById("farm-production-queue").innerHTML = productionQueue.map(function (job) {
      var status = job.status === "ready" ? "Gotowe" : job.status === "processing" ? "W produkcji · " + duration(job.remainingSeconds) : "W kolejce";
      var action = job.status === "ready" ? '<button class="primary" onclick="farmAction(\'collectFarmProduction\',{queueId:' + Number(job.id) + '})">Odbierz ' + Number(job.outputQuantity) + '</button>' : '';
      return '<article class="business-stock-row"><span><strong>' + esc(job.name) + '</strong><small>' + status + '</small></span>' + action + '</article>';
    }).join("") || '<p class="muted">Kolejka jest pusta.</p>';
    document.getElementById("farm-products").innerHTML = products.map(function (product) {
      return '<article class="business-stock-row"><span>' + esc(product.name) + ' · ' + Number(product.inventoryAmount) + ' szt.<small>Skup ' + cash(product.marketPriceCents) + '/szt.</small></span>' +
        (Number(product.inventoryAmount) > 0 ? '<button class="primary" onclick="farmAction(\'sellFarmProduct\',{productKey:\'' + esc(product.key) + '\'})">Sprzedaj wszystko · ' + cash(Number(product.marketPriceCents) * Number(product.inventoryAmount) * (Number(product.rewardMultiplier) || 1)) + '</button>' : '') + '</article>';
    }).join("") || '<p class="muted">Brak receptur.</p>';
    document.getElementById("farm-product-orders").innerHTML = productOrders.map(function (order) {
      var product = products.find(function (entry) { return entry.key === order.productKey; });
      var hasCargo = product && Number(product.inventoryAmount) >= Number(order.quantity);
      var truck = machines.find(function (machine) { return machine.key === "farm_truck"; });
      var action = order.isMine
        ? '<button class="secondary" onclick="farmAction(\'setFarmProductOrderWaypoint\',{orderId:' + Number(order.id) + '})">Wyznacz trase</button>' +
          '<button class="primary" ' + (!hasCargo || !truck || !truck.spawned ? 'disabled' : '') +
          ' onclick="farmAction(\'deliverFarmProductOrder\',{orderId:' + Number(order.id) + '})">Rozlicz dostawe</button>'
        : '<button class="secondary" onclick="farmAction(\'acceptFarmProductOrder\',{orderId:' + Number(order.id) + '})">Podejmij</button>';
      var destination = order.isMine ? '<p>Cel: ' + esc(order.destination || "punkt odbioru") + ' ? dostawe wykonaj prowadzac ciezarowke gospodarstwa.</p>' : '';
      var truckLevel = truck ? Math.max(1, Number(truck.upgradeLevel) || 1) : 1;
      var truckMultiplier = 1 + Math.max(0, truckLevel - 1) * 0.025;
      var weatherBonus = Math.max(0, Number(order.weatherBonusPercent) || 0);
      var estimatedPayout = Number(order.rewardCents) * 1.15 * (Number(data.logisticsRewardMultiplier) || 1) * truckMultiplier * (1 + weatherBonus / 100);
      return '<article class="help-card"><div class="eyebrow">' + (order.isMine ? 'TWOJE ZLECENIE' : 'ODBIOR ? 48 GODZIN') + '</div><h3>' + esc(order.name) + '</h3>' +
        '<p>Wymagane: ' + Number(order.quantity) + ' szt. ? wypłata z ciężarówką ' + cash(estimatedPayout) + (weatherBonus > 0 ? ' · premia pogodowa +' + weatherBonus + '%' : '') + '</p>' + destination + action + '</article>';
    }).join("") || '<p class="muted">Tablica jest pusta. Nowe zlecenia pojawia sie po uzupelnieniu ofert skupu.</p>';
    var cooperativePanel = document.getElementById("farm-cooperative-orders");
    if (cooperativePanel) cooperativePanel.innerHTML = '<p class="muted">Mistrzostwo wspolpracy ' + Number(data.cooperationSkillLevel || 1) + '/50 | Limit dostawy ' + Number(data.cooperativeContributionLimit || 250) + ' szt. | Wspolne cele rozwijaja specjalizacje farmera.</p>' + (cooperativeOrders.length ? cooperativeOrders.map(function (order) {
      var target = Math.max(1, Number(order.target) || 1);
      var delivered = Math.min(target, Math.max(0, Number(order.delivered) || 0));
      var remaining = Math.max(0, target - delivered);
      var contributionLimit = Math.max(250, Number(data.cooperativeContributionLimit) || 250);
      var available = Math.min(remaining, Math.max(0, Number(order.available) || 0), contributionLimit);
      var percent = Math.round(delivered / target * 100);
      var inputId = "farm-coop-quantity-" + Number(order.id);
      var contribution = Number(order.mineQuantity) || 0;
      var unitReward = Math.floor((Number(order.rewardCents) || 0) / target);
      var action = available > 0
        ? '<label>Ilosc <input id="' + inputId + '" type="number" min="1" max="' + available + '" value="' + Math.min(available, 10) + '" /></label>' +
          '<button class="primary" onclick="contributeFarmCooperativeOrder(' + Number(order.id) + ',\'' + inputId + '\')">Dostarcz surowiec</button>'
        : '<button class="secondary" disabled>Brak plonu w ekwipunku i silosie</button>';
      return '<article class="help-card farm-coop-order"><div class="eyebrow">WSPOLNY CEL FARMEROW</div><h3>' + esc(order.cropName) + '</h3>' +
        '<p>Cel: ' + delivered + ' / ' + target + ' szt. · Twoj udzial: ' + contribution + ' szt.</p>' +
        '<div class="achievement-progress"><span style="width:' + percent + '%"></span></div>' +
        '<div class="job-meta"><span>Pozostalo: ' + remaining + ' szt.</span><span>Farmerow: ' + Number(order.contributorCount) + '</span><span>Ok. ' + cash(unitReward) + ' / szt.</span></div>' +
        '<small>Twoje dotychczasowe wyplaty: ' + cash(Number(order.mineRewardCents) || 0) + '</small>' + action + '</article>';
    }).join("") : '<article class="help-card"><p>Wszystkie wspolne zamowienia sa zamkniete. Nowe cele pojawia sie na tablicy skupu.</p></article>');
    var cooperativeProductPanel = document.getElementById("farm-cooperative-product-orders");
    if (cooperativeProductPanel) cooperativeProductPanel.innerHTML = cooperativeProductOrders.length ? cooperativeProductOrders.map(function (order) {
      var target = Math.max(1, Number(order.target) || 1);
      var delivered = Math.min(target, Math.max(0, Number(order.delivered) || 0));
      var remaining = Math.max(0, target - delivered);
      var contributionLimit = Math.max(250, Number(data.cooperativeContributionLimit) || 250);
      var available = Math.min(remaining, Math.max(0, Number(order.available) || 0), contributionLimit);
      var percent = Math.round(delivered / target * 100);
      var inputId = "farm-coop-product-quantity-" + Number(order.id);
      var action = available > 0
        ? '<label>Ilosc <input id="' + inputId + '" type="number" min="1" max="' + available + '" value="' + Math.min(available, 5) + '" /></label>' +
          '<button class="primary" onclick="contributeFarmCooperativeProductOrder(' + Number(order.id) + ',\'' + inputId + '\')">Dostarcz produkt</button>'
        : '<button class="secondary" disabled>Brak gotowego produktu w ekwipunku</button>';
      return '<article class="help-card farm-coop-order"><div class="eyebrow">WSPOLNE ZAMOWIENIE PRODUKCJI</div><h3>' + esc(order.productName) + '</h3>' +
        '<p>Cel: ' + delivered + ' / ' + target + ' szt. · Twoj udzial: ' + Number(order.mineQuantity || 0) + ' szt.</p>' +
        '<div class="achievement-progress"><span style="width:' + percent + '%"></span></div>' +
        '<div class="job-meta"><span>Pozostalo: ' + remaining + ' szt.</span><span>Farmerow: ' + Number(order.contributorCount) + '</span>' +
        '<span>Ok. ' + cash(Math.floor(Number(order.rewardCents) / target)) + ' / szt.</span></div>' +
        '<small>Twoja wyplata: ' + cash(Number(order.mineRewardCents) || 0) + ' · Dostepne u Ciebie: ' + Number(order.available) + '</small>' + action + '</article>';
    }).join("") : '<article class="help-card"><p>Brak aktywnych celow produkcyjnych. Nowe zamowienia pojawia sie po odswiezeniu tablicy.</p></article>';
    var marketStock = [];
    cropList.forEach(function (crop) {
      var available = Math.min(Number(crop.inventoryQuantity) || 0, Number(crop.storedQuantity) || 0);
      if (available > 0) marketStock.push({ itemName: crop.harvestItem, label: crop.name, quantity: available, price: Number(crop.marketPriceCents) || 100 });
    });
    products.forEach(function (product) {
      if (Number(product.inventoryAmount) > 0) marketStock.push({ itemName: product.outputItem, label: product.name,
        quantity: Number(product.inventoryAmount), price: Number(product.marketPriceCents) || 100 });
    });
    var marketForm = marketStock.length
      ? '<article class="business-stock-row"><label>Twój towar <select id="farm-market-item" onchange="selectFarmMarketStock()">' + marketStock.map(function (item) {
          return '<option value="' + esc(item.itemName) + '" data-quantity="' + item.quantity + '" data-price="' + item.price + '">' + esc(item.label) + ' · ' + item.quantity + ' szt.</option>';
        }).join("") + '</select></label><label>Ilość <input id="farm-market-quantity" type="number" min="1" max="' + marketStock[0].quantity + '" value="1" /></label>' +
        '<label>Cena/szt. <input id="farm-market-price" type="number" min="0.01" step="0.01" value="' + (marketStock[0].price / 100).toFixed(2) + '" /></label>' +
        '<small>Twoja prowizja od sprzedaży: ' + (Number(data.marketFeePercent) || 5).toFixed(1) + '%</small><button class="primary" onclick="createFarmMarketListing()">Wystaw ofertę</button></article>'
      : '<p class="muted">Nie masz w ekwipunku towarów dostępnych do wystawienia.</p>';
    var marketOffers = marketListings.map(function (listing) {
      var controls = listing.isMine
        ? '<button class="secondary" onclick="farmAction(\'cancelFarmMarketListing\',{listingId:' + Number(listing.id) + '})">Anuluj i odbierz</button>'
        : '<label>Ilość <input id="farm-market-buy-' + Number(listing.id) + '" type="number" min="1" max="' + Number(listing.quantity) + '" value="1" /></label>' +
          '<button class="primary" onclick="buyFarmMarketListing(' + Number(listing.id) + ')">Kup</button>';
      return '<article class="business-stock-row"><span><strong>' + esc(listing.itemLabel) + ' · ' + Number(listing.quantity) + ' szt.</strong><small>' +
        esc(listing.sellerName || 'Farmer') + ' · ' + cash(listing.unitPriceCents) + ' / szt.</small></span>' + controls + '</article>';
    }).join("") || '<p class="muted">Giełda czeka na pierwsze oferty graczy.</p>';
    var marketPagination = marketPageCount > 1
      ? '<div class="job-meta farm-market-pagination"><button class="secondary" ' + (marketPage <= 0 ? 'disabled' : '') +
        ' onclick="changeFarmMarketPage(' + (marketPage - 1) + ')">Poprzednia</button><span>Strona ' + (marketPage + 1) +
        ' z ' + marketPageCount + ' · ' + marketTotal + ' ofert</span><button class="secondary" ' + (marketPage >= marketPageCount - 1 ? 'disabled' : '') +
        ' onclick="changeFarmMarketPage(' + (marketPage + 1) + ')">Następna</button></div>' :
        '<p class="muted">Ofert: ' + marketTotal + '</p>';
    document.getElementById("farm-market").innerHTML = marketForm + marketOffers + marketPagination;
    var animalMarketOffers = animalMarketListings.map(function (listing) {
      var controls = listing.isMine
        ? '<button class="secondary" onclick="farmAction(\'cancelFarmAnimalMarketListing\',{listingId:' + Number(listing.id) + '})">Anuluj i zwroc zwierze</button>'
        : listing.canBuy
          ? '<button class="primary" onclick="farmAction(\'buyFarmAnimalMarketListing\',{listingId:' + Number(listing.id) + '})">Kup zwierze</button>'
          : '<small class="muted">Wymagany odpowiedni budynek i wolne miejsce</small>';
      return '<article class="business-stock-row"><span><strong>' + esc(listing.animalName) + ' (' + (listing.animalSex === "male" ? "samiec" : "samica") + ')</strong><small>' +
        esc(listing.sellerName || 'Rolnik') + ' - oferta #' + Number(listing.id) + '</small></span><strong>' + cash(listing.priceCents) + '</strong>' + controls + '</article>';
    }).join("") || '<p class="muted">Brak zwierzat na gieldzie.</p>';
    var animalMarketPagination = animalMarketPageCount > 1
      ? '<div class="job-meta farm-market-pagination"><button class="secondary" ' + (animalMarketPage <= 0 ? 'disabled' : '') +
        ' onclick="changeFarmAnimalMarketPage(' + (animalMarketPage - 1) + ')">Poprzednia</button><span>Strona ' + (animalMarketPage + 1) +
        ' z ' + animalMarketPageCount + ' - ' + animalMarketTotal + ' ofert</span><button class="secondary" ' +
        (animalMarketPage >= animalMarketPageCount - 1 ? 'disabled' : '') + ' onclick="changeFarmAnimalMarketPage(' + (animalMarketPage + 1) + ')">Nastepna</button></div>'
      : '<p class="muted">Oferty zwierzat: ' + animalMarketTotal + '</p>';
    document.getElementById("farm-animal-market").innerHTML = animalMarketOffers + animalMarketPagination;
    document.getElementById("farm-plots").innerHTML = visiblePlots.map(function (plot) {
      var actions = "";
      if (plot.isMine || plot.isWorker) {
        if (plot.tree) {
          var treeStatus = plot.tree.status === "ready"
            ? '<button class="primary" onclick="farmAction(\'harvestFarmTree\',{plotId:' + Number(plot.id) + '})">Zbierz owoce</button>'
            : plot.tree.status === "stump"
              ? '<p class="muted">Drzewo wyczerpało zbiory.</p>' + (plot.isMine ? '<button class="secondary" onclick="farmAction(\'clearFarmTreeStump\',{plotId:' + Number(plot.id) + '})">Usuń pień · $100</button>' : '')
              : '<p class="muted">' + (plot.tree.status === "regrowing" ? 'Owoce odrastają' : 'Drzewo dojrzewa') + ' · gotowe za ' + duration(plot.tree.remainingSeconds) + '</p>';
          actions = '<p class="muted">Sad: ' + esc(plot.tree.name) + ' · ' + Number(plot.tree.harvestsRemaining) + ' zbiorów pozostało</p>' + treeStatus;
        } else if (plot.crop) {
          var percent = plot.crop.growthSeconds > 0 ? Math.min(100, Math.floor(plot.crop.ageSeconds * 100 / plot.crop.growthSeconds)) : 100;
          var cropQuality = Math.max(0, Math.min(100, Number(plot.crop.qualityPercent) || 0));
          var seedMasteryLevel = Math.max(1, Number(plot.crop.seedMasteryLevel) || 1);
          actions = '<p class="muted">' + esc(plot.crop.name) + ' | jakosc ' + cropQuality + '% | mistrzostwo nasion ' + seedMasteryLevel + '/20 | wzrost ' + percent + '% | przewidywany plon ' + Number(plot.crop.expectedYield) + '</p>' +
            '<button class="secondary" ' + (Number(plot.moisture) >= 100 || cropQuality >= 100 ? 'disabled' : '') + ' onclick="farmAction(\'irrigateFarmPlot\',{plotId:' + Number(plot.id) + '})">Podlej (+8 jakosci) - 25 zl</button> ' +
            '<button class="secondary" ' + (Number(plot.fertility) >= 100 || cropQuality >= 100 ? 'disabled' : '') + ' onclick="farmAction(\'fertilizeFarmPlot\',{plotId:' + Number(plot.id) + '})">Nawoz lub kompost (+15 jakosci)</button> ' +
            '<button class="primary" ' + (!plot.crop.ready ? 'disabled' : '') + ' onclick="farmAction(\'harvestFarmCrop\',{plotId:' + Number(plot.id) + '})">' +
            (plot.crop.ready ? 'Zbierz plon' : 'Gotowe za ' + duration(plot.crop.remainingSeconds)) + '</button>';
        } else {
          actions = cropList.map(function (crop) {
            var greenhouseLevel = Number(plot.greenhouseLevel) || 0;
            var canPlant = crop.plantable || greenhouseLevel > 0;
            var baseYieldPercent = crop.plantable ? Number(crop.seasonYieldPercent) : Math.min(83, 15 + greenhouseLevel * 17);
            var sameCrop = plot.lastCropKey === crop.key;
            var rotationFactor = sameCrop
              ? Math.max(0.70, 1 - 0.10 * Math.min(3, Number(plot.consecutiveCrops) || 1))
              : (plot.lastCropKey ? 1.08 : 1);
            var yieldPercent = Math.round(baseYieldPercent * rotationFactor);
            return '<button class="secondary" ' + (!canPlant || Number(crop.seedQuantity) < 1 ? 'disabled' : '') +
              ' onclick="farmAction(\'plantFarmCrop\',{plotId:' + Number(plot.id) + ',cropKey:\'' + esc(crop.key) + '\'})">Zasadź ' + esc(crop.name) +
              ' (' + Number(crop.seedQuantity) + ' nas. · plon ' + yieldPercent + '%)</button>';
          }).join(" ");
          if (plot.lastCropKey) actions = '<p class="muted">Płodozmian: ostatnio ' + esc(plot.lastCropName || plot.lastCropKey) +
            ' · zmiana uprawy +8%, powtórka obniża plon do -30%.</p>' + actions;
          if (plot.isMine) actions += treeTypes.filter(function (tree) { return Number(tree.saplingQuantity) > 0; }).map(function (tree) {
            return '<button class="secondary" onclick="farmAction(\'plantFarmTree\',{plotId:' + Number(plot.id) + ',treeKey:\'' + esc(tree.key) + '\'})">Posadź ' + esc(tree.name) + ' · sadzonki ' + Number(tree.saplingQuantity) + '</button>';
          }).join(" ");
        }
        if (plot.isMine) {
          actions += ' <button class="secondary" onclick="farmAction(\'renewFarmLease\',{plotId:' + Number(plot.id) + '})">Przedłuż dzierżawę · ' + cash(plot.leasePriceCents) + '</button>';
          var workerInput = 'farm-worker-' + Number(plot.id);
          var workers = Array.isArray(plot.workers) ? plot.workers : [];
          var recruitmentInput = 'farm-recruitment-' + Number(plot.id);
          actions += '<div class="farm-worker-tools"><strong>Nabor do ekipy farmy</strong><input id="' + recruitmentInput +
            '" maxlength="240" value="' + esc(plot.recruitmentMessage || "Szukam pracownikow do wspolnej pracy na farmie.") +
            '" placeholder="Opisz kogo szukasz"><button class="secondary" onclick="farmManageRecruitment(' +
            Number(plot.id) + ',true,\'' + recruitmentInput + '\')">' + (plot.recruiting ? 'Zapisz ogloszenie' : 'Otworz nabor') +
            '</button>' + (plot.recruiting ? '<button class="danger" onclick="farmManageRecruitment(' + Number(plot.id) +
              ',false)">Zamknij nabor</button>' : '') + '</div>';
          actions += '<div class="farm-worker-tools"><strong>Wspólna praca · ' + workers.length + '/5</strong>' +
            '<div class="farm-worker-form"><input id="' + workerInput + '" maxlength="' + farmWorkerMaxUsername + '" placeholder="login gracza" />' +
            '<button class="secondary" onclick="farmManageWorker(' + Number(plot.id) + ',false,\'' + workerInput + '\')">Dodaj</button></div>' +
            workers.map(function (worker) {
              return '<div class="business-stock-row"><span>' + esc(worker.name) + '</span><button class="secondary" onclick="farmManageWorker(' +
                Number(plot.id) + ',true,\'' + esc(worker.name) + '\')">Usuń</button></div>';
            }).join("") + '</div>';
        } else {
          actions += '<p class="muted">Pracujesz na tej działce jako zaproszony członek ekipy.</p>';
        }
      } else if (!plot.ownerId) {
        actions = atPlotLimit
          ? '<button class="primary" disabled>Limit dzialek (' + ownedPlotCount + '/' + maximumLeasedPlotsPerAccount + ')</button><p class="muted">Zwolnij jedna dzialke, aby wydzierzawic kolejna.</p>'
          : '<button class="primary" onclick="farmAction(\'leaseFarmPlot\',{plotId:' + Number(plot.id) + '})">Dzierzaw ' + cash(plot.leasePriceCents) + ' / tydz.</button>';
      } else {
        actions = '<p class="muted">Dzierżawca: ' + esc(plot.ownerName || "gracz") + '</p>';
      }
      return '<article class="help-card"><div class="eyebrow">DZIAŁKA ' + Number(plot.id) + '</div><h3>' + esc(plot.name) + '</h3>' +
        '<div class="job-meta"><span>Żyzność ' + Number(plot.fertility) + '%</span><span>Wilgotność ' + Number(plot.moisture) + '%</span></div>' + actions + '</article>';
    }).join("") || '<p class="muted">Pola są chwilowo niedostępne.</p>';
    if (plots.length > plotPageSize) {
      document.getElementById("farm-plots").innerHTML += '<div class="job-meta farm-plot-pagination"><button class="secondary" ' +
        (window.farmPlotPage === 0 ? 'disabled' : '') + ' onclick="changeFarmPlotPage(' + (window.farmPlotPage - 1) + ')">Poprzednie</button>' +
        '<span>Strona ' + (window.farmPlotPage + 1) + ' z ' + plotPageCount + ' · ' + plots.length + ' działek</span><button class="secondary" ' +
        (window.farmPlotPage >= plotPageCount - 1 ? 'disabled' : '') + ' onclick="changeFarmPlotPage(' + (window.farmPlotPage + 1) + ')">Następne</button></div>';
    }
    var hiringBoard = document.getElementById("farm-hiring-board");
    if (hiringBoard) hiringBoard.innerHTML = workerPostings.map(function (posting) {
      var status = posting.isMine ? "Twoje ogloszenie" : posting.isWorker ? "Jestes juz w tej ekipie" :
        posting.hasApplication ? "Podanie oczekuje na decyzje" : Number(posting.workerCount) >= 5 ? "Ekipa pelna" : "Nabor otwarty";
      var applyForm = posting.hasApplication
        ? '<button class="secondary" onclick="cancelFarmWorkerApplication(' + Number(posting.applicationId) + ',' + Number(posting.plotId) + ')">Wycofaj podanie</button>'
        : !posting.isMine && !posting.isWorker && Number(posting.workerCount) < 5
          ? '<div class="farm-worker-form"><textarea id="farm-application-' + Number(posting.plotId) +
            '" maxlength="240" rows="2" placeholder="Napisz krotko o sobie (10-240 znakow)"></textarea><button class="primary" onclick="applyForFarmWorker(' +
            Number(posting.plotId) + ')">Wyslij podanie</button></div>' : '';
      return '<article class="help-card"><div class="eyebrow">' + esc(status) + ' - ' + Number(posting.workerCount) + '/5</div><h3>' +
        esc(posting.plotName) + '</h3><p>Gospodarz: ' + esc(posting.ownerName) + '</p><p>' + esc(posting.message) +
        '</p><p class="muted">Zmiana pracownika farmy wyplaca ' + cash(Number(data.farmhandPay) * 100) + ' po ' +
        Number(data.farmhandTasks || 5) + ' czynnosciach. Plon trafia do osoby, ktora zasiala uprawe.</p>' + applyForm + '</article>';
    }).join("") || '<p class="muted">Brak otwartych naborow. Dzierzawcy moga otworzyc nabor przy swojej dzialce.</p>';
    if (hiringBoard && workerPostingPageCount > 1) {
      hiringBoard.innerHTML += '<div class="job-meta farm-plot-pagination"><button class="secondary" ' +
        (workerPostingPage <= 0 ? 'disabled' : '') + ' onclick="changeFarmWorkerPage(' + (workerPostingPage - 1) + ')">Poprzednia</button>' +
        '<span>Nabory ' + workerPostingTotal + ' · strona ' + (workerPostingPage + 1) + ' z ' + workerPostingPageCount + '</span><button class="secondary" ' +
        (workerPostingPage >= workerPostingPageCount - 1 ? 'disabled' : '') + ' onclick="changeFarmWorkerPage(' + (workerPostingPage + 1) + ')">Następna</button></div>';
    }
    var applicationList = document.getElementById("farm-hiring-applications");
    if (applicationList) applicationList.innerHTML = workerApplications.length
      ? '<h4>Podania do Twoich ekip</h4>' + workerApplications.map(function (application) {
        return '<article class="business-stock-row"><div><strong>' + esc(application.applicantName) + ' - ' + esc(application.plotName) +
          '</strong><small>' + esc(application.message) + '</small></div><div class="admin-buttons"><button class="primary" onclick="reviewFarmWorkerApplication(' +
          Number(application.id) + ',' + Number(application.plotId) + ',true)">Przyjmij</button><button class="danger" onclick="reviewFarmWorkerApplication(' +
          Number(application.id) + ',' + Number(application.plotId) + ',false)">Odrzuc</button></div></article>';
      }).join("")
      : '<p class="muted">Nie masz oczekujacych podan do swoich dzialek.</p>';
    document.getElementById("farm-contracts").innerHTML = contracts.map(function (contract) {
      var accepted = contract.isMine === true && contract.status === "accepted";
      var action = accepted
        ? '<button class="primary" onclick="farmAction(\'deliverFarmContract\',{contractId:' + Number(contract.id) + '})">Dostarcz plon</button>'
        : '<button class="secondary" onclick="farmAction(\'acceptFarmContract\',{contractId:' + Number(contract.id) + '})">Podejmij kontrakt</button>';
      return '<article class="help-card"><div class="eyebrow">KONTRAKT ' + (accepted ? 'W TOKU' : 'SKUP') + '</div><h3>' + esc(contract.cropName) + '</h3>' +
        '<p>Wymagane: ' + Number(contract.quantity) + ' szt. · wypłata ' + cash(Number(contract.rewardCents) * (Number(data.cropRewardMultiplier) || 1)) + '</p>' + action + '</article>';
    }).join("") || '<p class="muted">Aktualnie brak kontraktów. Nowe pojawią się po odświeżeniu tablicy skupu.</p>';
  };
  window.changeFarmPlotPage = function (page) {
    window.farmPlotPage = Math.max(0, Number(page) || 0);
    if (window.currentFarmingData) window.updateFarming(window.currentFarmingData);
  };
  window.changeFarmWorkerPage = function (page) {
    var current = window.currentFarmingData || {};
    window.farmAction("refreshFarming", {
      marketPage: Number(current.marketPage) || 0,
      workerPage: Math.max(0, Number(page) || 0),
      animalMarketPage: Number(current.animalMarketPage) || 0,
    });
  };
  window.changeFarmMarketPage = function (page) {
    var current = window.currentFarmingData || {};
    window.farmAction("refreshFarming", {
      marketPage: Math.max(0, Number(page) || 0),
      workerPage: Number(current.workerPage) || 0,
      animalMarketPage: Number(current.animalMarketPage) || 0,
    });
  };
  window.changeFarmAnimalMarketPage = function (page) {
    var current = window.currentFarmingData || {};
    window.farmAction("refreshFarming", {
      marketPage: Number(current.marketPage) || 0,
      workerPage: Number(current.workerPage) || 0,
      animalMarketPage: Math.max(0, Number(page) || 0),
    });
  };
  window.listFarmAnimalOnMarket = function (animalId) {
    var input = document.getElementById("farm-animal-price-" + Number(animalId));
    var price = Number(input && input.value);
    if (!Number.isFinite(price) || price <= 0) return;
    window.farmAction("listFarmAnimalOnMarket", {
      animalId: Number(animalId),
      priceCents: Math.round(price * 100),
    });
  };
  window.selectFarmMarketStock = function () {
    var select = document.getElementById("farm-market-item");
    var option = select && select.options[select.selectedIndex];
    if (!option) return;
    var quantity = document.getElementById("farm-market-quantity");
    var price = document.getElementById("farm-market-price");
    var available = Math.max(1, Number(option.getAttribute("data-quantity")) || 1);
    quantity.max = String(available);
    quantity.value = String(Math.min(Number(quantity.value) || 1, available));
    price.value = ((Number(option.getAttribute("data-price")) || 100) / 100).toFixed(2);
  };
  window.createFarmMarketListing = function () {
    var select = document.getElementById("farm-market-item");
    var quantity = document.getElementById("farm-market-quantity");
    var price = document.getElementById("farm-market-price");
    if (!select || !quantity || !price) return;
    window.farmAction("listFarmMarketItem", { itemName: select.value, quantity: Number(quantity.value), unitPriceCents: Math.round(Number(price.value) * 100) });
  };
  window.contributeFarmCooperativeOrder = function (orderId, inputId) {
    var input = document.getElementById(inputId);
    window.farmAction("contributeFarmCooperativeOrder", { orderId: Number(orderId), quantity: Number(input && input.value) || 1 });
  };
  window.contributeFarmCooperativeProductOrder = function (orderId, inputId) {
    var input = document.getElementById(inputId);
    window.farmAction("contributeFarmCooperativeProductOrder", { orderId: Number(orderId), quantity: Number(input && input.value) || 1 });
  };
  window.buyFarmMarketListing = function (listingId) {
    var quantity = document.getElementById("farm-market-buy-" + Number(listingId));
    window.farmAction("buyFarmMarketItem", { listingId: Number(listingId), quantity: Number(quantity && quantity.value) || 1 });
  };
  window.farmAction = function (action, data) {
    data = data || {};
    if (data.contractId) data.plotId = data.contractId;
    send(action, JSON.stringify(data));
  };
  window.farmManageWorker = function (plotId, remove, inputId) {
    var input = document.getElementById(inputId);
    var username = remove ? String(inputId || "") : String(input && input.value || "").trim();
    if (!username) return;
    window.farmAction(remove ? "removeFarmWorker" : "manageFarmWorker", { plotId: Number(plotId), username: username });
    if (input && !remove) input.value = "";
  };
  window.farmManageRecruitment = function (plotId, open, inputId) {
    var input = inputId ? document.getElementById(inputId) : null;
    window.farmAction("setFarmWorkerRecruitment", { plotId: Number(plotId), open: open === true, message: String(input && input.value || "").trim() });
  };
  window.applyForFarmWorker = function (plotId) {
    var input = document.getElementById("farm-application-" + Number(plotId));
    window.farmAction("applyForFarmWorker", { plotId: Number(plotId), message: String(input && input.value || "").trim() });
    if (input) input.value = "";
  };
  window.reviewFarmWorkerApplication = function (applicationId, plotId, accept) {
    window.farmAction("reviewFarmWorkerApplication", { applicationId: Number(applicationId), plotId: Number(plotId), accept: accept === true });
  };
  window.cancelFarmWorkerApplication = function (applicationId, plotId) {
    window.farmAction("cancelFarmWorkerApplication", { applicationId: Number(applicationId), plotId: Number(plotId) });
  };
  window.updateAchievements = function (rows) {
    var list = document.getElementById("achievement-list");
    achievementRows = Array.isArray(rows) ? rows : [];
    var entries = achievementRows;
    list.innerHTML = entries.length
      ? entries
          .map(function (achievement) {
            var goal = Math.max(1, Number(achievement.goal) || 1);
            var progress = Math.min(goal, Number(achievement.progress) || 0);
            var percentage = Math.round((progress / goal) * 100);
            var status = achievement.completed ? "Ukończone" : "W toku";
            return (
              '<article class="job-card achievement-card"><div class="store-symbol ' +
              (achievement.completed ? "green" : "blue") +
              '">' +
              (achievement.completed ? "✓" : "★") +
              '</div><h3>' +
              esc(achievement.title) +
              "</h3><p>" +
              esc(achievement.description) +
              '</p><div class="job-meta"><span>' +
              status +
              "</span><span>" +
              progress +
              " / " +
              goal +
              '</span></div><div class="achievement-progress"><span style="width:' +
              percentage +
              '%"></span></div><small>Nagroda: ' +
              cash(achievement.reward) +
              "</small></article>"
            );
          })
          .join("")
      : '<article class="help-card"><p>Brak dostępnych osiągnięć.</p></article>';
  };
  window.updateAchievementProgress = function (key, amount, goal) {
    var entry = achievementRows.find(function (row) { return row.key === String(key); });
    if (!entry) return;
    var target = Math.max(1, Number(goal) || Number(entry.goal) || 1);
    entry.goal = target;
    entry.progress = Math.min(target, Math.max(0, Number(entry.progress) || 0) + Math.max(0, Number(amount) || 0));
    if (entry.progress >= target) entry.completed = true;
    if (isPageVisible("achievements")) window.updateAchievements(achievementRows);
  };
  window.updateDailyContracts = function (date, rows) {
    var list = document.getElementById("daily-contract-list");
    if (!list) return;
    dailyContractDate = String(date || "");
    dailyContractRows = Array.isArray(rows) ? rows : [];
    var contracts = dailyContractRows;
    list.innerHTML = contracts.length
      ? contracts.map(function (contract) {
          var goal = Math.max(1, Number(contract.goal) || 1);
          var progress = Math.min(goal, Number(contract.progress) || 0);
          var completed = contract.completed === true;
          var claimed = contract.claimed === true;
          var percentage = Math.round((progress / goal) * 100);
          var button = claimed
            ? '<button class="secondary" disabled>Odebrano</button>'
            : '<button class="' + (completed ? 'primary' : 'secondary') + '" ' +
                (completed ? 'onclick="send(&quot;claimDailyContract&quot;,&quot;' + esc(contract.key) + '&quot;)"' : 'disabled') +
                '>' + (completed ? 'Odbierz wypłatę' : 'W trakcie') + '</button>';
          return '<article class="job-card achievement-card daily-contract-card"><div class="store-symbol ' +
            (completed ? 'green' : 'blue') + '">★</div><h3>' + esc(contract.label) + '</h3><p>' +
            esc(contract.description) + '</p><div class="job-meta"><span>' + esc(date || '') +
            '</span><span>' + progress + ' / ' + goal + '</span></div><div class="achievement-progress"><span style="width:' +
            percentage + '%"></span></div><small>Nagroda: ' + cash(contract.reward) + '</small>' + button + '</article>';
        }).join("")
      : '<article class="help-card"><p>Brak aktywnych zleceń na dziś.</p></article>';
    if (isPageVisible("activityHub")) renderActivityHub();
  };
  window.updateDailyContractProgress = function (date, key, amount, goal) {
    if (String(date || "") !== dailyContractDate) return;
    var contract = dailyContractRows.find(function (row) { return row.key === String(key); });
    if (!contract) return;
    var target = Math.max(1, Number(goal) || Number(contract.goal) || 1);
    contract.goal = target;
    contract.progress = Math.min(target, Math.max(0, Number(contract.progress) || 0) + Math.max(0, Number(amount) || 0));
    if (contract.progress >= target) contract.completed = true;
    if (isPageVisible("dailyContracts")) window.updateDailyContracts(dailyContractDate, dailyContractRows);
  };
  window.updateCityProjects = function (period, rows) {
    var list = document.getElementById("city-project-list");
    if (!list) return;
    cityProjectPeriod = String(period || "");
    cityProjectRows = Array.isArray(rows) ? rows : [];
    list.innerHTML = cityProjectRows.length
      ? cityProjectRows.map(function (project, index) {
          var goal = Math.max(1, Number(project.goal) || 1);
          var progress = Math.min(goal, Math.max(0, Number(project.progress) || 0));
          var personalGoal = Math.max(1, Number(project.personalGoal) || 1);
          var personalProgress = Math.min(personalGoal, Math.max(0, Number(project.personalProgress) || 0));
          var complete = project.completed === true || progress >= goal;
          var eligible = personalProgress >= personalGoal;
          var claimed = project.claimed === true;
          var globalPercent = Math.round(progress / goal * 100);
          var personalPercent = Math.round(personalProgress / personalGoal * 100);
          var status = claimed ? "Nagroda odebrana" : complete ? (eligible ? "Cel osiągnięty · nagroda dostępna" : "Cel osiągnięty · dołącz do następnego projektu") : "Projekt w toku";
          var button = claimed
            ? '<button class="secondary" disabled>Odebrano</button>'
            : complete && eligible
              ? '<button class="primary" onclick="window.claimCityProject(' + index + ')">Odbierz ' + cash(project.rewardCents) + '</button>'
              : '<button class="secondary" disabled>' + (complete ? 'Brak wymaganego wkładu' : 'W trakcie') + '</button>';
          return '<article class="job-card city-project-card"><div class="store-symbol ' + (complete ? 'green' : 'blue') + '">✦</div>' +
            '<h3>' + esc(project.label) + '</h3><p>' + esc(project.description) + '</p>' +
            '<div class="job-meta"><span>' + esc(status) + '</span><span>' + progress + ' / ' + goal + '</span></div>' +
            '<div class="achievement-progress"><span style="width:' + globalPercent + '%"></span></div>' +
            '<small>Twój wkład: ' + personalProgress + ' / ' + personalGoal + '</small>' +
            '<div class="achievement-progress city-project-personal"><span style="width:' + personalPercent + '%"></span></div>' +
            '<small>Okres ' + esc(cityProjectPeriod) + ' · nagroda ' + cash(project.rewardCents) + '</small>' + button + '</article>';
        }).join("")
      : '<article class="help-card"><p>Brak aktywnych projektów miasta.</p></article>';
    if (isPageVisible("activityHub")) renderActivityHub();
  };
  window.claimCityProject = function (index) {
    var project = cityProjectRows[Math.floor(Number(index) || 0)];
    if (project && project.key) send("claimCityProject", String(project.key));
  };
  window.updateAdminFactions = function (data) {
    if (!player || Number(player.adminRank) < 2) return;
    var manager = document.getElementById("admin-faction-manager");
    manager.classList.remove("hidden");
    var applications = Array.isArray(data.applications) ? data.applications : [];
    var members = Array.isArray(data.members) ? data.members : [];
    var factionsList = Array.isArray(data.factions) ? data.factions : [];
    var applicationList = document.getElementById("admin-faction-applications");
    applicationList.innerHTML = applications.length
      ? applications.map(function (application) {
          var id = Number(application.id) || 0;
          return '<article class="help-card"><h4>' + esc(application.username) + '</h4><p>' +
            esc(application.factionLabel) + (application.createdAt ? ' · ' + esc(application.createdAt) : '') +
            '</p><div class="admin-buttons"><button class="primary" onclick="send(\'adminFactionDecision\',\'approve|' + id + '\')">Przyjmij</button>' +
            '<button class="danger" onclick="send(\'adminFactionDecision\',\'reject|' + id + '\')">Odrzuć</button></div></article>';
        }).join("")
      : '<article class="help-card"><p>Brak oczekujących podań.</p></article>';
    var memberList = document.getElementById("admin-faction-members");
    memberList.innerHTML = members.length
      ? members.map(function (member) {
          var id = Number(member.id) || 0;
          var options = factionsList.map(function (faction) {
            return '<option value="' + esc(faction.key) + '" ' +
              (member.faction === faction.key ? 'selected' : '') + '>' + esc(faction.label) + '</option>';
          }).join("");
          var selectId = "admin-faction-member-" + id;
          return '<article class="help-card admin-faction-member"><h4>' + esc(member.username) +
            '</h4><p>Obecnie: ' + esc(member.factionLabel) + '</p><select id="' + selectId + '">' +
            options + '<option value="none">Bez frakcji</option></select><button class="secondary" onclick="send(\'adminFactionMember\',\'' +
            id + '|\' + document.getElementById(\'' + selectId + '\').value)">Zapisz zmianę</button></article>';
        }).join("")
      : '<article class="help-card"><p>Brak członków frakcji.</p></article>';
  };
  window.updateDispatch = function (rows) {
    var list = document.getElementById("dispatch-list");
    var calls = Array.isArray(rows) ? rows : [];
    list.innerHTML = calls.length
      ? calls
          .map(function (call) {
            var action = "";
            if (call.isAssigned && call.status === "accepted") {
              action =
                '<button class="primary" onclick="send(\'completeServiceCall\',' +
                Number(call.id) +
                ')">Zakończ na miejscu</button>';
            } else if (call.canRespond && call.status === "open") {
              action =
                '<button class="primary" onclick="send(\'acceptServiceCall\',' +
                Number(call.id) +
                ')">Przyjmij zgłoszenie</button>';
            } else if (call.isCaller && call.status === "open") {
              action =
                '<button class="secondary" onclick="send(\'cancelServiceCall\',' +
                Number(call.id) +
                ')">Anuluj zgłoszenie</button>';
            }
            var state = call.status === "accepted"
              ? "Przyjęte przez " + esc(call.responderName || "służbę")
              : "Oczekuje na służbę";
            return (
              '<article class="job-card dispatch-card"><div class="eyebrow">' +
              esc(call.serviceLabel) +
              " · #" +
              Number(call.id) +
              '</div><h3>' +
              esc(call.callerName || "Zgłaszający") +
              "</h3><p>" +
              esc(call.description) +
              '</p><div class="job-meta"><span>' +
              state +
              '</span><span>' +
              Number(call.x).toFixed(1) +
              ", " +
              Number(call.y).toFixed(1) +
              '</span></div>' +
              action +
              "</article>"
            );
          })
          .join("")
      : '<article class="help-card"><p>Nie ma teraz aktywnych zgłoszeń.</p></article>';
  };
  document.querySelectorAll(".nav").forEach(function (e) {
    e.addEventListener("click", function () {
      if (e.id === "admin-nav") {
        window.showAdminPanel();
        return;
      }
      window.navigate(e.dataset.page);
    });
  });
  document.querySelectorAll("#auth input").forEach(function (input) {
    input.addEventListener("keydown", function (event) {
      if (event.key === "Enter") window.auth();
    });
  });
  window.send = send;
  window.savePropertyRentPrice = function (propertyKey) {
    var input = document.getElementById("rent-price-" + propertyKey);
    var priceCents = Math.round((Number(input && input.value) || 0) * 100);
    send("setPropertyRentPrice", propertyKey + "|" + priceCents);
  };
  window.sendRoleplayInteraction = function (action) {
    var input = document.getElementById("roleplay-message");
    var message = input.value.trim();
    if (!message) return;
    send("roleplayInteraction", action + "|" + message);
    input.value = "";
    input.focus();
  };
  window.closeUI = function () {
    if (window.mta) mta.triggerEvent("rpg:uiAction", "close");
  };
  window.showHelp = function () {
    window.openDashboardPage("help");
  };
  window.openStore = function (kind) {
    send("openShop", kind);
  };
  window.sendServiceCall = function () {
    var service = document.getElementById("dispatch-service").value;
    var description = document.getElementById("dispatch-description").value.trim();
    if (description.length < 8 || description.length > 180) {
      window.notify("Opisz sytuację w 8–180 znakach.", "error");
      return;
    }
    send("createServiceCall", service + "|" + description);
  };
  window.adminAction = function (command) {
    if (!player || Number(player.adminRank) < 1) return;
    var target = document.getElementById("admin-target").value.trim();
    var value = document.getElementById("admin-value").value.trim();
    var reason = document.getElementById("admin-reason").value.trim();
    if (command === "setfaction")
      value = document.getElementById("admin-faction").value;
    if (command === "adminadd")
      value = document.getElementById("admin-rank-select").value;
    send("adminCommand", [command, target, value, reason].join("|"));
  };
  window.openShop = function (kind) {
    if (kind === "fuel") {
      window.showDashboardView("fuel");
      return;
    }
    if (kind === "vehicleMarket") {
      window.showDashboardView("vehicleMarket");
      renderMarketSelector();
      renderMarket();
      return;
    }
    if (kind === "properties") {
      window.showDashboardView("properties");
      return;
    }
    if (kind === "bank") {
      window.showDashboardView("bank");
      return;
    }
    window.showDashboardView("shops");
    var root = document.getElementById("shop-content");
    if (kind === "items")
      root.innerHTML =
        '<div class="cards-grid">' +
        items
          .map(function (i) {
            return (
              '<article class="store-card"><h3>' +
              i[1] +
              "</h3><p>" +
              i[3] +
              '</p><div class="job-meta"><span>' +
              i[2] +
              '</span></div><button class="primary" onclick="send(&quot;buyItem&quot;,&quot;' +
              i[0] +
              '&quot;)">Kup</button></article>'
            );
          })
          .join("") +
        "</div>";
    else if (kind === "clothes")
      root.innerHTML =
        '<div class="cards-grid">' +
        clothes
          .map(function (c) {
            return (
              '<article class="store-card"><div class="store-symbol purple">✦</div><h3>' +
              c[1] +
              "</h3><p>Strój postaci • model " +
              c[0] +
              '</p><div class="job-meta"><span>' +
              c[2] +
              '</span></div><button class="primary" onclick="send(&quot;buySkin&quot;,' +
              c[0] +
              ')">Kup i załóż</button></article>'
            );
          })
          .join("") +
        "</div>";
    else if (kind === "tuning")
      root.innerHTML = `
        <div class="cards-grid">
          <article class="store-card">
            <div class="store-symbol orange">⚙</div>
            <h3>Naprawa</h3>
            <p>Pełna naprawa i opony • ${cash(player.tuningPrices.repair)}</p>
            <button class="primary" onclick="send(&quot;tuneRepair&quot;)">
              Napraw pojazd
            </button>
          </article>
          <article class="store-card">
            <h3>Część tuningowa</h3>
            <p>ID ulepszenia • ${cash(player.tuningPrices.upgrade)}</p>
            <div class="shop-control">
              <input id="upgrade-id" type="number" value="1010">
              <button
                class="primary"
                onclick="send(&quot;tuneUpgrade&quot;,Number(document.getElementById(&quot;upgrade-id&quot;).value))"
              >Zamontuj</button>
            </div>
          </article>
          <article class="store-card">
            <h3>Malowanie</h3>
            <p>Wariant lakieru • ${cash(player.tuningPrices.paint)}</p>
            <div class="shop-control">
              <button class="secondary" onclick="send(&quot;tunePaint&quot;,0)">
                Lakier 1
              </button>
              <button class="secondary" onclick="send(&quot;tunePaint&quot;,1)">
                Lakier 2
              </button>
              <button class="secondary" onclick="send(&quot;tunePaint&quot;,2)">
                Lakier 3
              </button>
            </div>
          </article>
        </div>`;
  };
  window.bankTransfer = function (action) {
    var value = Number(document.getElementById("bank-amount").value);
    var cents = Math.round(value * 100);
    if (Number.isFinite(cents) && cents > 0) send(action, cents);
  };
  window.sendBankTransfer = function () {
    var username = document.getElementById("transfer-recipient").value.trim();
    var amount = Number(document.getElementById("transfer-amount").value);
    var cents = Math.round(amount * 100);
    if (/^[a-z0-9_]{3,24}$/i.test(username) && Number.isFinite(cents) && cents > 0) {
      send("bankTransfer", username + "," + cents);
    }
  };
  window.createOrganization = function () {
    var input = document.getElementById("organization-name");
    if (input) send("createOrganization", input.value.trim());
  };
  window.listVehicleOnMarket = function () {
    var id = Number(document.getElementById("market-vehicle").value);
    var amount = Number(document.getElementById("market-price").value);
    var cents = Math.round(amount * 100);
    if (Number.isInteger(id) && Number.isFinite(cents) && cents > 0) {
      send("listVehicle", id + "," + cents);
    }
  };
  window.refuelVehicle = function () {
    var liters = Number(document.getElementById("fuel-amount").value);
    if (Number.isFinite(liters) && liters > 0) send("refuelVehicle", liters);
  };
  window.notify = function (message, kind) {
    var area = document.getElementById("toast-area"),
      item = document.createElement("div");
    item.className = "toast " + (kind || "info");
    item.textContent = message;
    area.appendChild(item);
    setTimeout(function () {
      item.remove();
    }, 3500);
  };
  window.moneyUpdated = function (balance) {
    if (!player) return;
    player.moneyCents = Number(balance) || 0;
    document.getElementById("money-label").textContent = cash(
      player.moneyCents,
    );
    document.getElementById("overview-money").textContent = cash(
      player.moneyCents,
    );
    renderPlayerPanel();
  };
  window.inventoryUpdated = function (value) {
    if (player) {
      player.inventory = value || {};
      renderItems();
      renderPropertyStorage(propertyStorage);
      document.getElementById("craft-wood").textContent = Number(player.inventory.drewno) || 0;
      document.getElementById("craft-ore").textContent = Number(player.inventory.ruda) || 0;
    }
  };
  window.needsUpdated = function (hunger, thirst) {
    if (!player) return;
    player.needs = {
      hunger: Math.max(0, Math.min(100, Number(hunger) || 0)),
      thirst: Math.max(0, Math.min(100, Number(thirst) || 0)),
    };
    var label = document.getElementById("needs-label");
    var playerLabel = document.getElementById("player-needs-label");
    var value = player.needs.hunger + "% / " + player.needs.thirst + "%";
    if (label) label.textContent = value;
    if (playerLabel) playerLabel.textContent = value;
  };
})();

(function () {
  "use strict";
  var player = null;
  var authMode = "login";
  var world = { propertyCatalog: [], properties: {}, bankCents: 0 };
  var marketListings = [];
  var activities = null;
  var factions = {
    police: "Policja",
    fire: "Straż pożarna",
    ems: "Pogotowie ratunkowe",
  };
  var jobs = [
    ["courier", "Kurier", 1, 180, "Dostarczaj paczki w Los Santos."],
    ["cleaner", "Pracownik komunalny", 1, 230, "Odbieraj odpady na trasie."],
    ["taxi", "Taksówkarz", 2, 300, "Przewoź pasażerów między punktami."],
    ["lumber", "Drwal", 3, 390, "Zbieraj drewno i dostarczaj do tartaku."],
    [
      "trucker",
      "Kierowca ciężarówki",
      4,
      550,
      "Realizuj dłuższe zlecenia transportowe.",
    ],
    [
      "coop",
      "Ekipa przeprowadzkowa • co-op",
      3,
      700,
      "Zlecenie wymaga dwóch graczy.",
    ],
    ["bus", "Kierowca autobusu", 2, 320, "Obsługuj przystanki komunikacji miejskiej."],
    ["warehouse", "Magazynier", 2, 350, "Zbieraj i dostarczaj ładunki w magazynie."],
    ["miner", "Górnik", 4, 620, "Pracuj przy wydobyciu i dostarczaj urobek."],
  ];
  var items = [
    ["water", "Woda", "1,50 zł", "Uzupełnienie zapasów"],
    ["sandwich", "Kanapka", "4,50 zł", "Szybka przekąska"],
    ["medkit", "Apteczka", "25,00 zł", "Przywraca zdrowie"],
    ["repairkit", "Zestaw naprawczy", "40,00 zł", "Naprawia prywatne auto"],
    ["phone", "Smartfon", "300,00 zł", "Numer telefonu i wiadomości SMS"],
  ];
  var clothes = [
    [7, "Codzienny strój", "800,00 zł"],
    [15, "Strój elegancki", "1 200,00 zł"],
    [23, "Ubranie sportowe", "950,00 zł"],
    [29, "Strój uliczny", "750,00 zł"],
    [46, "Strój biznesowy", "1 500,00 zł"],
    [60, "Kurtka skórzana", "1 100,00 zł"],
  ];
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
  };
  window.updateProfile = function (data) {
    player = data || player;
    if (!player) return;
    world.bankCents = Number(player.bankCents) || world.bankCents || 0;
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
    document.getElementById("stop-job").classList.toggle("hidden", !player.job);
    document.getElementById("admin-nav").classList.toggle("hidden", rank < 1);
    document.getElementById("admin-rank").textContent = rank
      ? ["", "Moderator", "Administrator", "Właściciel"][rank]
      : "";
    if (rank < 1 && !document.getElementById("admin-panel").classList.contains("hidden")) {
      window.showDashboardView("overview");
    }
    renderJobs();
    renderItems();
    renderVehicles();
    renderFactions();
    renderProperties();
    renderOrganization();
    document.getElementById("bank-balance").textContent = cash(world.bankCents);
    renderPlayerPanel();
  };
  window.updateSocial = function (data) {
    world = data || world;
    if (player) player.bankCents = Number(world.bankCents) || 0;
    renderProperties();
    renderOrganization();
    document.getElementById("bank-balance").textContent = cash(world.bankCents);
    renderPlayerPanel();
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
  function renderJobs() {
    document.getElementById("jobs-list").innerHTML = jobs
      .map(function (j) {
        var locked = Number(player.level) < j[2];
        return (
          '<article class="job-card"><h3>' +
          esc(j[1]) +
          "</h3><p>" +
          esc(j[4]) +
          '</p><div class="job-meta"><span>Poziom ' +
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
          (locked ? "Niedostępna" : "Rozpocznij przy punkcie") +
          "</button></article>"
        );
      })
      .join("");
  }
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
      fishing_rod: "Wędka",
      fish: "Ryba",
      rare_fish: "Rzadka ryba",
      drewno: "Drewno",
      ruda: "Ruda",
    };
    document.getElementById("inventory-list").innerHTML = entries.length
      ? entries
          .map(function (e) {
            var use = ["water", "sandwich", "medkit", "repairkit"].indexOf(e[0]) !== -1;
            return (
              '<div class="item-row"><div><strong>' +
              esc(labels[e[0]] || e[0]) +
              "</strong><small>Ilość: " +
              Number(e[1]) +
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
              (row.marketListingId ? "disabled" : "") +
              ' onclick="send(&quot;spawnVehicle&quot;,' +
              Number(row.id) +
              ')">' +
              (row.marketListingId ? "Wystawiony na giełdzie" : "Wyciągnij") +
              "</button></div>"
            );
          })
          .join("")
      : '<div class="vehicle-row"><div><strong>Brak prywatnych pojazdów</strong><small>Zdaj prawo jazdy B i kup auto.</small></div></div>';
  }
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
              (vehicle.marketListingId ? "disabled" : "") +
              ">" +
              esc(vehicle.name || "Pojazd") +
              " • ID " +
              Number(vehicle.id) +
              (vehicle.marketListingId ? " • wystawiony" : "") +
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
              '</span></div><button class="primary" onclick="send(&quot;buyVehicleListing&quot;,' +
              Number(listing.id) +
              ')">Kup pojazd</button></article>'
            );
          })
          .join("")
      : '<div class="item-row"><strong>Brak aktualnych ogłoszeń na giełdzie.</strong></div>';
  }
  function renderFactions() {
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
  }
  function renderProperties() {
    var list = document.getElementById("properties-list");
    if (!list) return;
    var properties = world.propertyCatalog || [];
    list.innerHTML = properties.length
      ? properties
          .map(function (property) {
            var owned = !!(world.properties && world.properties[property.key]);
            return (
              '<article class="store-card"><div class="store-symbol blue">⌂</div><h3>' +
              esc(property.name) +
              '</h3><p>Cena: ' +
              cash(property.price) +
              '</p><button class="' +
              (owned ? "secondary" : "primary") +
              '" ' +
              (owned ? "disabled" : "") +
              ' onclick="send(&quot;buyProperty&quot;,&quot;' +
              esc(property.key) +
              '&quot;)">' +
              (owned ? "Twoja nieruchomość" : "Kup przy wejściu") +
              "</button></article>"
            );
          })
          .join("")
      : '<div class="item-row"><strong>Brak dostępnych nieruchomości.</strong></div>';
  }
  function renderOrganization() {
    var panel = document.getElementById("organization-panel");
    if (!panel) return;
    var organization = world.organization;
    if (organization) {
      panel.innerHTML = `
        <article class="help-card">
          <h3>${esc(organization.name)}</h3>
          <p>Ranga: ${organization.rank === "leader" ? "Lider" : "Członek"}</p>
          <p>Lider zaprasza graczy komendą <code>/orginvite nick</code>.</p>
          ${
            organization.rank === "leader"
              ? "<p>Lider musi przekazać przywództwo przed opuszczeniem organizacji.</p>"
              : '<button class="danger" onclick="send(\'leaveOrganization\')">Opuść organizację</button>'
          }
        </article>`;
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
        <p>Dołączanie do istniejącej: zaakceptuj zaproszenie komendą <code>/orgaccept</code>.</p>
      </article>`;
  }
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
    document.querySelectorAll(".nav").forEach(function (e) {
      e.classList.toggle("active", e.dataset.page === page);
    });
    if (page === "activities") send("refreshActivities");
    if (page === "achievements") send("refreshAchievements");
    if (page === "dispatch") send("refreshDispatch");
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
            '</p><div class="job-meta"><span>Poziom poszukiwania</span><span>' + "★".repeat(stars) +
            '</span></div><button class="secondary" onclick="send(&quot;setWaypointToPlayer&quot;,&quot;' +
            esc(suspect.username) + '&quot;)">Pokaż na radarze</button></article>';
        }).join("")
      : '<article class="help-card"><p>Brak aktywnych poszukiwań.</p></article>';
  };
  window.updatePhone = function (data) {
    data = data || {};
    document.getElementById("phone-number").textContent = data.number || "Brak numeru";
    document.getElementById("phone-fee").textContent = cash(data.smsFee || 0);
    var messages = Array.isArray(data.messages) ? data.messages : [];
    document.getElementById("phone-messages").innerHTML = messages.length
      ? messages.map(function (message) {
          var outgoing = message.outgoing === true || Number(message.outgoing) === 1;
          var other = outgoing ? message.receiver_number : message.sender_number;
          var name = outgoing ? message.receiver_name : message.sender_name;
          return '<article class="phone-message ' + (outgoing ? "outgoing" : "incoming") + '"><div><strong>' +
            (outgoing ? "Do " : "Od ") + esc(name || "gracza") + " (" + esc(other || "brak numeru") +
            ')</strong><small>' + esc(message.sent_at || "") + '</small></div><p>' + esc(message.message) + "</p></article>";
        }).join("")
      : '<article class="help-card"><p>Nie masz jeszcze wiadomości SMS.</p></article>';
  };
  window.sendSms = function () {
    var number = document.getElementById("sms-recipient").value.trim();
    var message = document.getElementById("sms-message").value.trim();
    if (!/^\d{12}$/.test(number) || !message || message.length > 280) {
      window.notify("Wpisz 12-cyfrowy numer i wiadomość do 280 znaków.", "error");
      return;
    }
    send("sendSms", number + "|" + message);
    document.getElementById("sms-message").value = "";
  };
  window.updateActivities = function (data) {
    activities = data || {};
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
  window.updateAchievements = function (rows) {
    var list = document.getElementById("achievement-list");
    var entries = Array.isArray(rows) ? rows : [];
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
            <p>Pełna naprawa i opony • 100,00 zł</p>
            <button class="primary" onclick="send(&quot;tuneRepair&quot;)">
              Napraw pojazd
            </button>
          </article>
          <article class="store-card">
            <h3>Część tuningowa</h3>
            <p>ID ulepszenia • 250,00 zł</p>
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
            <p>Wariant lakieru • 500,00 zł</p>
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
      document.getElementById("craft-wood").textContent = Number(player.inventory.drewno) || 0;
      document.getElementById("craft-ore").textContent = Number(player.inventory.ruda) || 0;
    }
  };
})();

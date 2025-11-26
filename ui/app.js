// WKWebView bridge (macOS) instead of chrome.webview (Windows)
const wv = {
  postMessage: (msg) => {
    if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.bridge) {
      window.webkit.messageHandlers.bridge.postMessage(msg);
    } else {
      console.warn('⚠️ WKWebView bridge not ready', msg);
    }
  }
};

// Global keyboard shortcut to enable right-click (for Web Inspector)
// Press Cmd+Option+I to toggle right-click menu
document.addEventListener('keydown', (e) => {
  if (e.metaKey && e.altKey && e.key === 'i') {
    console.log('🔧 DevTools shortcut pressed - right-click menu will work now');
    // Remove all contextmenu listeners to allow native menu
    document.querySelectorAll('*').forEach(el => {
      el.oncontextmenu = null;
    });
    alert('DevTools activés ! Vous pouvez maintenant faire clic droit → Inspecter');
  }
});

// ============ UTILITY FUNCTIONS ============

// Escape HTML to prevent XSS attacks
function escapeHtml(unsafe) {
  if (!unsafe) return '';
  return unsafe
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#039;");
}

function showToast(message, type = 'info', duration = 3000) {
  const container = document.getElementById('toastContainer');
  const toast = document.createElement('div');
  toast.className = `toast ${type}`;

  const iconName = type === 'success' ? 'check-circle' : type === 'error' ? 'x-circle' : 'info';

  toast.innerHTML = `
    <div class="flex items-start gap-3">
      <div class="text-xl">
        <i data-lucide="${iconName}" class="w-5 h-5"></i>
      </div>
      <div class="flex-1">
        <div class="font-medium text-white">${message}</div>
      </div>
      <button onclick="this.parentElement.parentElement.remove()" class="text-gray-400 hover:text-white">
        <i data-lucide="x" class="w-4 h-4"></i>
      </button>
    </div>
  `;
  container.appendChild(toast);

  // Initialize Lucide icons in the new toast
  lucide.createIcons();

  setTimeout(() => {
    toast.style.opacity = '0';
    toast.style.transform = 'translateX(100px)';
    setTimeout(() => toast.remove(), 300);
  }, duration);
}

function updateStatus(message) {
  const statusEl = document.getElementById('statusText');
  if (statusEl) {
    statusEl.textContent = message;
  }
  // Si l'élément n'existe pas, on ignore silencieusement
  console.log('Status:', message);
}

// ============ EVENT HANDLERS ============

document.getElementById('btnRefresh').addEventListener('click', () => {
  wv?.postMessage({ type: 'refresh' });
  showToast('Scan des fenêtres en cours...', 'info', 2000);
});

document.getElementById('btnSaveCfg').addEventListener('click', () => {
  showConfigModal();
});

document.getElementById('btnDefineHotkey')?.addEventListener('click', () => {
  showHotkeyModal();
});

// Event delegation for window cards
document.getElementById('windowsGrid').addEventListener('click', (ev) => {
  // Move up button
  const upBtn = ev.target.closest('[data-action="move-up"]');
  if (upBtn) {
    wv?.postMessage({ type: 'move', id: upBtn.dataset.id, dir: -1 });
    return;
  }

  // Move down button
  const downBtn = ev.target.closest('[data-action="move-down"]');
  if (downBtn) {
    wv?.postMessage({ type: 'move', id: downBtn.dataset.id, dir: 1 });
    return;
  }

  // Toggle switch
  const toggle = ev.target.closest('.toggle');
  if (toggle) {
    const id = toggle.dataset.id;
    const isActive = toggle.classList.contains('active');
    const newValue = !isActive;

    toggle.classList.toggle('active', newValue);
    wv?.postMessage({ type: 'toggle', id, value: newValue });
    return;
  }

  // Click on the entire card to focus (if not on toggle or buttons)
  const card = ev.target.closest('.window-card');
  if (card) {
    const id = card.dataset.id;
    wv?.postMessage({ type: 'focus', id });
    showToast('Fenêtre mise au premier plan', 'success', 2000);
  }
});

// Config list event delegation
document.getElementById('configList').addEventListener('click', (ev) => {
  const loadBtn = ev.target.closest('[data-action="load-config"]');
  if (loadBtn) {
    const name = loadBtn.dataset.name;
    wv?.postMessage({ type: 'loadConfig', name });
    showToast(`Configuration "${name}" chargée`, 'success');
    return;
  }

  const deleteBtn = ev.target.closest('[data-action="delete-config"]');
  if (deleteBtn) {
    const name = deleteBtn.dataset.name;
    console.log('Deleting config:', name);
    if (name) {
      console.log('Sending deleteConfig message with name:', name);
      wv?.postMessage({ type: 'deleteConfig', name });
      showToast(`Configuration "${name}" supprimée`, 'info');
    } else {
      console.error('No name found on delete button:', deleteBtn);
    }
    return;
  }
});

// ============ RENDERING FUNCTIONS ============

// Sortable instance for drag & drop
let sortableInstance = null;

// Store current saved configs for comparison
let currentSavedConfigs = [];
let previousEntries = []; // Track previous entries for differential updates
let isFirstLoad = true; // Track first data load to hide splash screen

// Hide splash screen with fade out animation
function hideSplashScreen() {
  const splash = document.getElementById('splashScreen');
  if (splash) {
    splash.classList.add('fade-out');
    // Remove from DOM after animation completes
    setTimeout(() => {
      splash.remove();
    }, 500); // Match CSS animation duration
  }
}

// Helper function to create a single window card HTML
function createCardHTML(e, cycleOrder) {
  const rawLabel = (e.windowTitleHint && e.windowTitleHint.trim()) ? e.windowTitleHint : e.name;
  const label = escapeHtml(rawLabel);
  const name = escapeHtml(e.name);

  return `
    <div class="window-card ${e.isSelected ? '' : 'inactive'} relative" data-id="${e.id}">
      <!-- Cycle order badge -->
      ${e.isSelected && cycleOrder ? `<div class="text-list">${cycleOrder}</div>` :'<i data-lucide="eye-off" class="w-3 h-3"></i>'}

      <!-- App Icon -->
      <div class="app-icon">
        ${e.iconBase64
          ? `<img src="data:image/png;base64,${e.iconBase64}" alt="${name}" />`
          : '<i data-lucide="gamepad-2" class="w-6 h-6"></i>'}
      </div>

      <!-- Main Content -->
      <div class="flex-1 min-w-0">
        <h3 class="font-light text-lg truncate" title="${label}">
          ${label}
        </h3>
      </div>

      <!-- Toggle -->
      <div
        class="toggle ${e.isSelected ? 'active' : ''}"
        data-id="${e.id}"
        title="${e.isSelected ? 'Désactiver du cycle' : 'Activer dans le cycle'}"
      ></div>

      <!-- Drag handle indicator -->
      <div class="drag-handle text-gray-500 hover:text-gray-300" title="Glisser pour réorganiser">
        <i data-lucide="grip-vertical" class="w-4 h-4"></i>
      </div>
    </div>
  `;
}

// Differential DOM update - only updates changed elements
function updateEntriesDifferential(entries, grid) {
  // Calculate cycle order for active windows
  const activeEntriesForCycle = entries.filter(e => e.isSelected);
  const cycleOrderMap = new Map();
  activeEntriesForCycle.forEach((e, idx) => {
    cycleOrderMap.set(e.id, idx + 1);
  });

  // Get current DOM elements
  const existingCards = Array.from(grid.querySelectorAll('.window-card'));
  const existingIds = existingCards.map(card => card.dataset.id);
  const newIds = entries.map(e => e.id);

  // Create maps for quick lookup
  const previousMap = new Map(previousEntries.map(e => [e.id, e]));
  const newMap = new Map(entries.map(e => [e.id, e]));
  const existingCardMap = new Map(existingCards.map(card => [card.dataset.id, card]));

  let needsIconRefresh = false;

  // 1. Update existing cards that have changed
  entries.forEach((newEntry) => {
    const oldEntry = previousMap.get(newEntry.id);
    const existingCard = existingCardMap.get(newEntry.id);

    if (existingCard && oldEntry) {
      // Check if anything changed
      const hasChanged =
        oldEntry.name !== newEntry.name ||
        oldEntry.windowTitleHint !== newEntry.windowTitleHint ||
        oldEntry.isSelected !== newEntry.isSelected ||
        oldEntry.iconBase64 !== newEntry.iconBase64;

      if (hasChanged) {
        // Replace the card content
        const cycleOrder = cycleOrderMap.get(newEntry.id);
        const tempDiv = document.createElement('div');
        tempDiv.innerHTML = createCardHTML(newEntry, cycleOrder);
        existingCard.replaceWith(tempDiv.firstElementChild);
        needsIconRefresh = true;
      }
    }
  });

  // 2. Remove cards that no longer exist
  existingIds.forEach(id => {
    if (!newIds.includes(id)) {
      const card = existingCardMap.get(id);
      if (card) card.remove();
    }
  });

  // 3. Add new cards
  newIds.forEach((id, index) => {
    if (!existingIds.includes(id)) {
      const newEntry = newMap.get(id);
      const cycleOrder = cycleOrderMap.get(newEntry.id);
      const tempDiv = document.createElement('div');
      tempDiv.innerHTML = createCardHTML(newEntry, cycleOrder);
      const newCard = tempDiv.firstElementChild;

      // Insert at correct position
      if (index === 0) {
        grid.insertBefore(newCard, grid.firstChild);
      } else {
        const prevId = newIds[index - 1];
        const prevCard = grid.querySelector(`[data-id="${prevId}"]`);
        if (prevCard && prevCard.nextSibling) {
          grid.insertBefore(newCard, prevCard.nextSibling);
        } else {
          grid.appendChild(newCard);
        }
      }
      needsIconRefresh = true;
    }
  });

  // 4. Reorder cards if needed (only if order changed)
  const currentOrder = Array.from(grid.querySelectorAll('.window-card')).map(c => c.dataset.id);
  const orderChanged = !currentOrder.every((id, idx) => id === newIds[idx]);

  if (orderChanged) {
    // Reorder without recreating elements
    newIds.forEach((id) => {
      const card = grid.querySelector(`[data-id="${id}"]`);
      if (card && card.parentNode === grid) {
        grid.appendChild(card); // Moves to end
      }
    });
  }

  // Refresh icons only if needed
  if (needsIconRefresh) {
    lucide.createIcons();
  }

  // Store current state for next comparison
  previousEntries = JSON.parse(JSON.stringify(entries));
}

// Full render - used for initial load or major changes
function renderEntriesFull(entries, grid) {
  // Calculate cycle order for active windows
  const activeEntriesForCycle = entries.filter(e => e.isSelected);
  const cycleOrderMap = new Map();
  activeEntriesForCycle.forEach((e, idx) => {
    cycleOrderMap.set(e.id, idx + 1);
  });

  grid.innerHTML = entries.map((e) => {
    const cycleOrder = cycleOrderMap.get(e.id);
    return createCardHTML(e, cycleOrder);
  }).join('');

  // Initialize Lucide icons after inserting HTML
  lucide.createIcons();

  // Initialize drag & drop
  initSortable();

  // Store current state for next comparison
  previousEntries = JSON.parse(JSON.stringify(entries));
}

window.renderEntries = (data) => {
  try {
    console.log('renderEntries called with:', data);
    console.log('entries:', data.entries);
    console.log('First entry:', data.entries?.[0]);

    // Log all property names to check casing
    if (data.entries?.[0]) {
      console.log('First entry keys:', Object.keys(data.entries[0]));
    }

    const { entries, activeConfig, savedConfigs, stats, hotkeyNext, hotkeyPrev } = data;

    // Update stored configs
    currentSavedConfigs = savedConfigs || [];

  // Update hotkeys
  document.getElementById('hotkeyNext').textContent = hotkeyNext || '-';
  document.getElementById('hotkeyPrev').textContent = hotkeyPrev || '-';

  // Update mouse buttons (will be added in data later)
  document.getElementById('mouseNext').textContent = data.mouseNext || '-';
  document.getElementById('mousePrev').textContent = data.mousePrev || '-';

  // Render config list
  const configList = document.getElementById('configList');
  if (savedConfigs && savedConfigs.length > 0) {
    // Clear existing content
    configList.innerHTML = '';

    // Create elements safely to prevent XSS
    savedConfigs.forEach(name => {
      const isActive = name === activeConfig;

      // Create wrapper div
      const wrapper = document.createElement('div');
      wrapper.className = 'flex gap-2 items-center';

      // Create load button
      const loadBtn = document.createElement('button');
      loadBtn.setAttribute('data-action', 'load-config');
      loadBtn.setAttribute('data-name', name);
      loadBtn.className = `config-item-name ${isActive ? 'config-item-active' : 'config-item-inactive'}`;
      loadBtn.title = name;
      loadBtn.textContent = name; // ✅ Safe: uses textContent instead of innerHTML

      // Create delete button
      const deleteBtn = document.createElement('button');
      deleteBtn.setAttribute('data-action', 'delete-config');
      deleteBtn.setAttribute('data-name', name);
      deleteBtn.className = 'btn-icon';
      deleteBtn.title = 'Supprimer';
      deleteBtn.innerHTML = '<i data-lucide="trash-2" class="w-4 h-4"></i>';

      // Assemble
      wrapper.appendChild(loadBtn);
      wrapper.appendChild(deleteBtn);
      configList.appendChild(wrapper);
    });

    // Initialize Lucide icons after inserting HTML
    lucide.createIcons();
  } else {
    configList.innerHTML = '<div class="text-xs text-gray-500 text-center py-4">Aucune configuration sauvegardée</div>';
  }

  // Render window cards
  const grid = document.getElementById('windowsGrid');
  const emptyState = document.getElementById('emptyState');

  console.log('📊 Rendering entries:', entries?.length || 0);
  console.log('📊 Stats:', stats);

  if (!entries || entries.length === 0) {
    console.warn('⚠️ No entries to display');
    if (grid) grid.style.display = 'none';
    if (emptyState) emptyState.style.display = 'block';
    updateStatus('Aucune fenêtre détectée');
    return;
  }

  console.log('✅ Will render', entries.length, 'entries');

  if (emptyState) emptyState.style.display = 'none';
  if (grid) grid.style.display = 'block';

  console.log('Active entries for cycle:', entries.filter(e => e.isSelected).length);

  try {
    // Use differential update if we have previous state, otherwise full render
    if (previousEntries.length > 0) {
      console.log('🔄 Using differential update');
      updateEntriesDifferential(entries, grid);
    } else {
      console.log('🆕 Using full render (first load)');
      renderEntriesFull(entries, grid);
    }

    console.log('Grid rendered successfully');
  } catch (err) {
    console.error('Error rendering grid:', err);
    if (grid) {
      grid.innerHTML = '<div class="text-center text-red-400 p-8">Erreur lors du rendu des fenêtres</div>';
    }
  }

    updateStatus(`${stats?.visible ?? 0} fenêtre(s) active(s) sur ${stats?.total ?? 0} suivie(s)`);

    // Hide splash screen on first successful load
    if (isFirstLoad) {
      console.log('🎨 First load complete - hiding splash screen');
      hideSplashScreen();
      isFirstLoad = false;
    }
  } catch (err) {
    console.error('❌ Error in renderEntries:', err);
    console.error('Stack:', err.stack);
    showToast('Erreur lors du rendu: ' + err.message, 'error', 5000);
  }
};

// ============ DRAG & DROP INITIALIZATION ============

function initSortable() {
  // Destroy previous instance if exists
  if (sortableInstance) {
    sortableInstance.destroy();
  }

  const grid = document.getElementById('windowsGrid');
  if (!grid) return;

  sortableInstance = new Sortable(grid, {
    animation: 150,              // Smooth animation
    ghostClass: 'sortable-ghost', // Class for the placeholder
    dragClass: 'sortable-drag',   // Class for the dragging item
    chosenClass: 'sortable-chosen', // Class when item is selected
    handle: '.drag-handle',       // Only the grip icon is draggable

    // WebView-specific fixes (Safari/WebKit has a bug where pointerdown doesn't fire after drag)
    forceFallback: true,         // Force fallback mode to avoid Safari 13+ drag bug (Issue #1571)
    fallbackTolerance: 3,        // Small movement required (3px) before drag starts
    fallbackOnBody: true,        // Append fallback element to body
    delay: 0,                    // No delay before drag
    delayOnTouchOnly: true,      // Delay only on touch devices
    swapThreshold: 1,            // Immediate swap feedback

    // Prevent dragging by the toggle or buttons
    filter: '.toggle, .btn-icon-compact',
    preventOnFilter: false,

    onStart: function(evt) {
      console.log('[DRAG] Started dragging:', evt.item.dataset.id);
    },

    onEnd: function(evt) {
      const id = evt.item.dataset.id;
      const oldIndex = evt.oldIndex;
      const newIndex = evt.newIndex;

      console.log('[DRAG] Dropped:', id, 'from', oldIndex, 'to', newIndex);

      // Send update to backend
      if (oldIndex !== newIndex) {
        wv?.postMessage({
          type: 'reorder',
          id: id,
          fromIndex: oldIndex,
          toIndex: newIndex
        });
      }
    }
  });

  console.log('✅ Sortable initialized');
}

// Status setter
window.setStatus = (msg) => {
  updateStatus(msg);
  showToast(msg, 'info', 3000);
};

// ============ MODAL MANAGEMENT ============

function showModal(modalId) {
  const overlay = document.getElementById('modalOverlay');
  const modal = document.getElementById(modalId);
  overlay.style.display = 'flex';
  modal.style.display = 'block';
}

function hideModal(modalId) {
  const overlay = document.getElementById('modalOverlay');
  const modal = document.getElementById(modalId);
  modal.style.display = 'none';
  overlay.style.display = 'none';
}

// Map JavaScript key codes to macOS Carbon virtual key codes
function jsKeyToMacOSKeyCode(e) {
  const code = e.code;

  // Letters A-Z
  const letterMap = {
    'KeyA': 0, 'KeyS': 1, 'KeyD': 2, 'KeyF': 3, 'KeyH': 4, 'KeyG': 5, 'KeyZ': 6, 'KeyX': 7,
    'KeyC': 8, 'KeyV': 9, 'KeyB': 11, 'KeyQ': 12, 'KeyW': 13, 'KeyE': 14, 'KeyR': 15,
    'KeyY': 16, 'KeyT': 17, 'KeyO': 31, 'KeyU': 32, 'KeyI': 34, 'KeyP': 35, 'KeyL': 37,
    'KeyJ': 38, 'KeyK': 40, 'KeyN': 45, 'KeyM': 46
  };

  // Numbers 0-9
  const digitMap = {
    'Digit1': 18, 'Digit2': 19, 'Digit3': 20, 'Digit4': 21, 'Digit6': 22,
    'Digit5': 23, 'Digit9': 25, 'Digit7': 26, 'Digit8': 28, 'Digit0': 29
  };

  // Special keys
  const specialKeys = {
    'Tab': 48, 'Space': 49, 'Enter': 36, 'Escape': 53, 'Backspace': 51,
    'ArrowLeft': 123, 'ArrowRight': 124, 'ArrowDown': 125, 'ArrowUp': 126,
    'F1': 122, 'F2': 120, 'F3': 99, 'F4': 118, 'F5': 96, 'F6': 97, 'F7': 98, 'F8': 100,
    'F9': 101, 'F10': 109, 'F11': 103, 'F12': 111, 'F13': 105, 'F14': 107, 'F15': 113,
    'F16': 106, 'F17': 64, 'F18': 79, 'F19': 80, 'F20': 90,
    'Minus': 27, 'Equal': 24, 'BracketLeft': 33, 'BracketRight': 30, 'Backslash': 42,
    'Semicolon': 41, 'Quote': 39, 'Comma': 43, 'Period': 47, 'Slash': 44, 'Backquote': 50
  };

  return letterMap[code] || digitMap[code] || specialKeys[code] || 0;
}

// Hotkey Modal
function showHotkeyModal() {
  showModal('hotkeyModal');
  document.getElementById('hotkeyDisplay').textContent = 'En attente...';

  // Listen for keydown
  const keyHandler = (e) => {
    e.preventDefault();

    // DEBUG: Log all key info
    console.log('Key event:', {
      key: e.key,
      code: e.code,
      keyCode: e.keyCode,
      which: e.which,
      ctrlKey: e.ctrlKey,
      altKey: e.altKey,
      shiftKey: e.shiftKey,
      metaKey: e.metaKey
    });

    // Show debug info in the modal temporarily
    const debugInfo = `key="${e.key}" code="${e.code}" keyCode=${e.keyCode}`;
    document.getElementById('hotkeyDisplay').textContent = debugInfo;

    // Cancel on Escape
    if (e.key === 'Escape') {
      document.removeEventListener('keydown', keyHandler);
      hideModal('hotkeyModal');
      return;
    }

    // Ignore modifier keys alone
    if (['Control', 'Alt', 'Shift', 'Meta'].includes(e.key)) {
      return;
    }

    // Check for modifiers
    const mods = [];
    if (e.ctrlKey) mods.push('Ctrl');
    if (e.altKey) mods.push('Alt');
    if (e.shiftKey) mods.push('Shift');
    if (e.metaKey) mods.push('Cmd');

    if (mods.length === 0) {
      document.getElementById('hotkeyDisplay').textContent = 'Ajoute au moins un modifieur (Ctrl/Alt/Shift/Cmd)';
      return;
    }

    const keyName = e.key.length === 1 ? e.key.toUpperCase() : e.key;
    const combo = [...mods, keyName].join(' + ');

    document.getElementById('hotkeyDisplay').textContent = combo;

    // Convert JS key code to macOS key code
    const macOSKeyCode = jsKeyToMacOSKeyCode(e);
    console.log('Setting hotkey:', combo, 'macOS keyCode:', macOSKeyCode, 'from code:', e.code);

    // Send to backend
    setTimeout(() => {
      wv?.postMessage({
        type: 'setHotkey',
        key: macOSKeyCode,
        ctrl: e.ctrlKey,
        alt: e.altKey,
        shift: e.shiftKey,
        win: e.metaKey
      });
      document.removeEventListener('keydown', keyHandler);
      hideModal('hotkeyModal');
      showToast(`Raccourci défini: ${combo}`, 'success');
    }, 500);
  };

  document.addEventListener('keydown', keyHandler);
}

// Config Modal
function showConfigModal() {
  showModal('configModal');
  const input = document.getElementById('configNameInput');
  input.value = '';
  input.focus();
}

document.getElementById('configModalCancel')?.addEventListener('click', () => {
  hideModal('configModal');
});

document.getElementById('configModalSave')?.addEventListener('click', () => {
  const name = document.getElementById('configNameInput').value.trim();
  if (!name) {
    showToast('Le nom ne peut pas être vide', 'error');
    return;
  }

  // Track config creation if it's a new config
  const isNewConfig = !currentSavedConfigs.includes(name);
  if (isNewConfig && window.posthog) {
    console.log('📊 [PostHog] Tracking config_created:', name);
    posthog.capture('config_created', {
      config_name: name
    });
  }

  wv?.postMessage({ type: 'saveConfig', name });
  hideModal('configModal');
  showToast(`Configuration "${name}" sauvegardée`, 'success');
});

// Enter key to save
document.getElementById('configNameInput')?.addEventListener('keydown', (e) => {
  if (e.key === 'Enter') {
    document.getElementById('configModalSave')?.click();
  } else if (e.key === 'Escape') {
    hideModal('configModal');
  }
});

// Delete Config Modal
let pendingDeleteConfigName = null;

function showDeleteConfigModal(name) {
  pendingDeleteConfigName = name;
  document.getElementById('deleteConfigName').textContent = `"${name}"`;
  showModal('deleteConfigModal');
}

document.getElementById('deleteConfigCancel')?.addEventListener('click', () => {
  pendingDeleteConfigName = null;
  hideModal('deleteConfigModal');
});

document.getElementById('deleteConfigConfirm')?.addEventListener('click', () => {
  if (pendingDeleteConfigName) {
    console.log('Sending deleteConfig message with name:', pendingDeleteConfigName);
    wv?.postMessage({ type: 'deleteConfig', name: pendingDeleteConfigName });
    showToast(`Configuration "${pendingDeleteConfigName}" supprimée`, 'info');
    pendingDeleteConfigName = null;
  }
  hideModal('deleteConfigModal');
});

// Click outside to close
document.getElementById('modalOverlay')?.addEventListener('click', (e) => {
  if (e.target.id === 'modalOverlay') {
    hideModal('hotkeyModal');
    hideModal('configModal');
    hideModal('mouseModal');
    hideModal('deleteConfigModal');
    pendingDeleteConfigName = null;
  }
});

// Mouse Button Modal - New unified version
let mouseBindings = {
  next: null,  // Will store button ID (1 or 2) or null
  prev: null   // Will store button ID (1 or 2) or null
};
let currentListeningSection = null; // 'next' or 'prev' or null
let mouseEventHandlers = null;

function showMouseModal() {
  showModal('mouseModal');

  // Load current bindings from Settings via the data that was sent to JS
  const currentNext = document.getElementById('mouseNext').textContent.trim();
  const currentPrev = document.getElementById('mousePrev').textContent.trim();

  // Parse current bindings
  mouseBindings.next = parseMouseButtonFromLabel(currentNext);
  mouseBindings.prev = parseMouseButtonFromLabel(currentPrev);

  // Update displays
  updateMouseDisplay('next', mouseBindings.next);
  updateMouseDisplay('prev', mouseBindings.prev);

  // Reset listening state
  currentListeningSection = null;

  // Setup section click handlers
  setupMouseSectionHandlers();
}

function parseMouseButtonFromLabel(label) {
  if (label === '-' || label === '' || label === '—') return null;
  if (label.includes('X1') || label.includes('Back')) return 3;
  if (label.includes('X2') || label.includes('Forward')) return 4;
  return null;
}

function updateMouseDisplay(action, buttonId) {
  const displayId = action === 'next' ? 'mouseNextDisplay' : 'mousePrevDisplay';
  const statusId = action === 'next' ? 'mouseNextStatus' : 'mousePrevStatus';
  const sectionId = action === 'next' ? 'mouseNextSection' : 'mousePrevSection';

  const displayEl = document.getElementById(displayId);
  const statusEl = document.getElementById(statusId);
  const sectionEl = document.getElementById(sectionId);

  if (buttonId === null) {
    displayEl.textContent = '-';
    statusEl.textContent = 'Cliquer pour setup';
    sectionEl.classList.remove('border-pink-500', 'bg-pink-500/10');
    sectionEl.classList.add('border-pink-500/30');
  } else {
    const btnName = buttonId === 3 ? 'X1 (Back)' : 'X2 (Forward)';
    displayEl.textContent = btnName;
    statusEl.textContent = 'Défini';
    sectionEl.classList.remove('border-pink-500/30');
    sectionEl.classList.add('border-pink-500');
  }

  // Update listening state
  if (currentListeningSection === action) {
    statusEl.textContent = 'En attente...';
    statusEl.classList.add('text-pink-400', 'animate-pulse');
    sectionEl.classList.add('border-pink-500', 'bg-pink-500/10');
  } else {
    statusEl.classList.remove('text-pink-400', 'animate-pulse');
    sectionEl.classList.remove('bg-pink-500/10');
  }
}

function setupMouseSectionHandlers() {
  // Remove any existing handlers
  if (mouseEventHandlers) {
    document.removeEventListener('mousedown', mouseEventHandlers.mousedown);
    document.removeEventListener('mouseup', mouseEventHandlers.mouseup);
    document.removeEventListener('auxclick', mouseEventHandlers.auxclick);
    document.removeEventListener('contextmenu', mouseEventHandlers.contextmenu);
    document.removeEventListener('keydown', mouseEventHandlers.keydown);
  }

  // Section click handlers
  const nextSection = document.getElementById('mouseNextSection');
  const prevSection = document.getElementById('mousePrevSection');

  nextSection.onclick = () => startListening('next');
  prevSection.onclick = () => startListening('prev');

  // Global mouse handler for catching X1/X2
  const mouseHandler = (e) => {
    if (!currentListeningSection) return;

    console.log('[FARMER DEBUG] Mouse event:', e.type, 'button:', e.button, 'buttons:', e.buttons);

    e.preventDefault();
    e.stopPropagation();

    // Right-click to clear (button 2 or buttons bitmask 2)
    if (e.button === 2 || (e.buttons & 2) !== 0) {
      console.log('[FARMER DEBUG] Right-click detected, clearing binding');
      const action = currentListeningSection;
      mouseBindings[action] = null;
      currentListeningSection = null; // Clear listening mode BEFORE updating display
      updateMouseDisplay(action, null);
      return false;
    }

    // Detect X1 and X2 using the buttons bitmask (more reliable in WebView)
    // X1 (Back) = bit 8, X2 (Forward) = bit 16
    let detectedButton = null;

    if ((e.buttons & 8) !== 0) {
      // X1 (Back) button pressed
      detectedButton = 3;
      console.log('[FARMER DEBUG] X1 (Back) button detected via buttons bitmask');
    } else if ((e.buttons & 16) !== 0) {
      // X2 (Forward) button pressed
      detectedButton = 4;
      console.log('[FARMER DEBUG] X2 (Forward) button detected via buttons bitmask');
    } else if (e.button === 3) {
      // Fallback: direct button value (might work in some browsers)
      detectedButton = 3;
      console.log('[FARMER DEBUG] X1 button detected via e.button');
    } else if (e.button === 4) {
      // Fallback: direct button value
      detectedButton = 4;
      console.log('[FARMER DEBUG] X2 button detected via e.button');
    }

    if (detectedButton !== null) {
      const action = currentListeningSection;
      mouseBindings[action] = detectedButton;
      currentListeningSection = null; // Clear listening mode BEFORE updating display
      updateMouseDisplay(action, detectedButton);
      return false;
    }
  };

  const contextmenuHandler = (e) => {
    if (currentListeningSection) {
      e.preventDefault();
      return false;
    }
  };

  const keydownHandler = (e) => {
    if (e.key === 'Escape') {
      // Stop listening if in listen mode
      if (currentListeningSection) {
        currentListeningSection = null;
        updateMouseDisplay('next', mouseBindings.next);
        updateMouseDisplay('prev', mouseBindings.prev);
      } else {
        // Close modal if not listening
        document.getElementById('mouseModalCancel').click();
      }
    }
  };

  mouseEventHandlers = {
    mousedown: mouseHandler,
    mouseup: mouseHandler,
    auxclick: mouseHandler,
    contextmenu: contextmenuHandler,
    keydown: keydownHandler
  };

  // Listen to multiple events to catch X1/X2 buttons
  document.addEventListener('mousedown', mouseHandler);
  document.addEventListener('mouseup', mouseHandler);
  document.addEventListener('auxclick', mouseHandler);
  document.addEventListener('contextmenu', contextmenuHandler);
  document.addEventListener('keydown', keydownHandler);
}

function startListening(action) {
  currentListeningSection = action;
  updateMouseDisplay('next', mouseBindings.next);
  updateMouseDisplay('prev', mouseBindings.prev);
}

// Save button handler
document.getElementById('mouseModalSave')?.addEventListener('click', () => {
  // Send both bindings to backend
  wv?.postMessage({
    type: 'setMouseButton',
    action: 'next',
    button: mouseBindings.next || 0 // 0 means clear
  });

  wv?.postMessage({
    type: 'setMouseButton',
    action: 'prev',
    button: mouseBindings.prev || 0 // 0 means clear
  });

  // Cleanup
  if (mouseEventHandlers) {
    document.removeEventListener('mousedown', mouseEventHandlers.mousedown);
    document.removeEventListener('mouseup', mouseEventHandlers.mouseup);
    document.removeEventListener('auxclick', mouseEventHandlers.auxclick);
    document.removeEventListener('contextmenu', mouseEventHandlers.contextmenu);
    document.removeEventListener('keydown', mouseEventHandlers.keydown);
    mouseEventHandlers = null;
  }

  hideModal('mouseModal');
  showToast('Raccourcis souris sauvegardés', 'success');
});

// Cancel button handler
document.getElementById('mouseModalCancel')?.addEventListener('click', () => {
  // Cleanup
  if (mouseEventHandlers) {
    document.removeEventListener('mousedown', mouseEventHandlers.mousedown);
    document.removeEventListener('mouseup', mouseEventHandlers.mouseup);
    document.removeEventListener('auxclick', mouseEventHandlers.auxclick);
    document.removeEventListener('contextmenu', mouseEventHandlers.contextmenu);
    document.removeEventListener('keydown', mouseEventHandlers.keydown);
    mouseEventHandlers = null;
  }
  currentListeningSection = null;
  hideModal('mouseModal');
});

// Main button to open modal
document.getElementById('btnDefineMouseShortcuts')?.addEventListener('click', () => {
  showMouseModal();
});

// ============ EXTERNAL LINKS ============

// Handle external links (open in default browser)
document.addEventListener('DOMContentLoaded', () => {
  document.querySelectorAll('.footer-link').forEach(link => {
    link.addEventListener('click', (e) => {
      e.preventDefault();
      const url = link.getAttribute('href');

      // Send message to C# to open URL in default browser
      wv?.postMessage({
        type: 'openUrl',
        url: url
      });
    });
  });

  // Track app opened event
  if (window.posthog) {
    console.log('📊 [PostHog] Tracking app_opened');
    posthog.capture('app_opened');
  }

  console.log('DOMContentLoaded - App ready');
});

// ============ INITIALIZATION ============

// Initial UI state
updateStatus('Prêt. Cliquez sur "Rafraîchir" pour scanner les fenêtres.');

console.log('DofusSwitcherWin UI loaded successfully ✨');

// Request initial data from Swift once JS is ready
setTimeout(() => {
  console.log('🔄 Requesting initial data from Swift...');
  wv?.postMessage({ type: 'refresh' });
}, 100);
// Progressive enhancement for the download button: reads /release.json and
// offers the installers that fit the visitor's operating system, here and in
// the section about phones and tablets. Without it
// (no JavaScript, release.json not published yet) the plain link to the
// GitHub releases page in the markup stays. Android is offered Google Play
// first, and the APK from GitHub as the other way.
(async () => {
  const root = document.getElementById('download');
  console.log("download.js: root", root);
  if (!root) return;

  document.querySelectorAll('[data-help]').forEach((button) => {
    button.addEventListener('click', () => {
      document.getElementById(`help-${button.dataset.help}`)?.showModal();
    });
  });
  // A click outside a dialog closes it.
  document.querySelectorAll('.install-help').forEach((help) => {
    help.addEventListener('click', (event) => {
      if (event.target === help) help.close();
    });
  });

  const uaData = navigator.userAgentData;
  const ua = navigator.userAgent;
  const platform = (uaData && uaData.platform) || navigator.platform || '';
  let os = 'other';
  if (/win/i.test(platform) || /Windows/.test(ua)) os = 'windows';
  else if (/mac/i.test(platform) || /Macintosh/.test(ua)) os = 'macos';
  else if (/linux|x11/i.test(platform) || /Linux|X11/.test(ua)) os = 'linux';
  // Android also says Linux, and an iPad asks for desktop sites as a Mac,
  // which has no touch screen.
  if (/Android/.test(ua)) os = 'android';
  else if (
    /iPhone|iPad|iPod/.test(ua) ||
    (os === 'macos' && navigator.maxTouchPoints > 1)
  ) {
    os = 'ios';
  }
  document.querySelector(`.platforms [data-system="${os}"]`)?.classList.add('yours');

  let release;
  try {
    const res = await fetch('/release.json', { cache: 'no-cache' });
    release = await res.json();
  } catch (_) {
    return;
  }
  const assets = Array.isArray(release.assets) ? release.assets : [];
  if (!assets.length) return;

  let arm = /arm|aarch64/i.test(ua);
  if (uaData && uaData.getHighEntropyValues) {
    try {
      const h = await uaData.getHighEntropyValues(['architecture']);
      arm = h.architecture === 'arm';
    } catch (_) { }
  }

  // What each file runs on, read from its name. The package formats spell the
  // architectures their own ways.
  const systemOf = ({ name }) => {
    if (/-source\.(tar\.gz|zip)$/i.test(name)) return 'source';
    if (/\.apk$/i.test(name)) return 'android';
    if (/\.ipa$/i.test(name)) return 'ios';
    if (/macos|\.dmg$/i.test(name)) return 'macos';
    if (/windows|\.exe$/i.test(name)) return 'windows';
    if (/\.(AppImage|flatpak|deb|rpm)$/i.test(name)) return 'linux';
    return null;
  };
  const archOf = ({ name }) => {
    if (/universal/i.test(name)) return 'Universal';
    if (/arm64|aarch64/i.test(name)) return 'ARM64';
    if (/x64|x86_64|amd64/i.test(name)) return 'x64';
    return null;
  };

  // The list's order: phones and tablets first, then by system, then
  // architecture with x86 first (a
  // universal build includes it), then package format. Anything not
  // recognized goes last.
  const rank = (order, value) => {
    const i = order.indexOf(value);
    return i < 0 ? order.length : i;
  };
  const sortKey = (a) => [
    rank(['android', 'ios', 'macos', 'windows', 'linux', 'source'], systemOf(a)),
    rank(['Universal', 'x64', 'ARM64'], archOf(a)),
    rank(['appimage', 'flatpak', 'deb', 'rpm'], a.name.split('.').pop().toLowerCase()),
  ];
  const sorted = [...assets].sort((a, b) => {
    const x = sortKey(a);
    const y = sortKey(b);
    return x[0] - y[0] || x[1] - y[1] || x[2] - y[2] || a.name.localeCompare(b.name);
  });

  // Small drawings of each system's logo, 24 by 24 unless they say otherwise,
  // as [shape, attributes].
  const logos = {
    // Angle brackets and a slash.
    source: [
      'Source code',
      [['path', { d: 'M8.5 7 3 12l5.5 5M15.5 7 21 12l-5.5 5M13.5 4.5l-3 15', fill: 'none', stroke: 'currentColor', 'stroke-width': 2, 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }]],
    ],
    // A robot's head.
    android: [
      'Android',
      [
        ['path', { d: 'M3 18a9 9 0 0 1 18 0z' }],
        ['path', { d: 'M7 11 5 7.5M17 11l2-3.5', stroke: 'currentColor', 'stroke-width': 1.6, 'stroke-linecap': 'round' }],
        ['circle', { cx: 8.3, cy: 14.5, r: 1.1, fill: '#000' }],
        ['circle', { cx: 15.7, cy: 14.5, r: 1.1, fill: '#000' }],
      ],
      '2 5 20 15',
    ],
    // The system's name in a badge: Apple's logo already stands for macOS.
    // A third entry is the drawing's own box, wider than the logos'.
    ios: [
      'iOS',
      [
        ['rect', { x: 0.5, y: 0.5, width: 29, height: 17, rx: 4.5 }],
        ['text', { x: 15, y: 13, 'text-anchor': 'middle', 'font-family': 'system-ui, sans-serif', 'font-size': 11.5, 'font-weight': 800, fill: '#0e0b16' }, 'iOS'],
      ],
      '0 0 30 18',
    ],
    macos: [
      'macOS',
      [
        ['path', { d: 'M12 7.2c1-.1 2.2-1 3.8-.9 1.6.1 2.9.8 3.7 2-3.2 2-2.7 6.4.6 7.7-.7 1.9-2.6 5.2-4.6 5.2-1.3 0-1.9-.8-3.5-.8s-2.3.8-3.5.8C6.100 21.200 3.200 16.600 3.200 13c0-4 2.600-6.700 5.200-6.700 1.600 0 2.7.9 3.6.9z' }],
        ['path', { d: 'M11.8 5.9c-.1-2.5 2-4.7 4.3-4.9.3 2.6-2.1 4.9-4.3 4.9z' }],
      ],
    ],
    windows: [
      'Windows',
      [['path', { d: 'M3 3h8.5v8.5H3zM12.5 3H21v8.5h-8.5zM3 12.5h8.5V21H3zM12.5 12.5H21V21h-8.5z' }]],
    ],
    // The penguin: body, belly, eyes, beak and feet.
    linux: [
      'Linux',
      [
        ['path', { d: 'M12 1.5c-3 0-4.3 2.3-4.3 5 0 2.3-.3 3.6-1.8 5.8C4.4 14.5 4 16.2 4 17.5c0 2.5 3.5 4 8 4s8-1.5 8-4c0-1.3-.4-3-1.9-5.2-1.5-2.2-1.8-3.5-1.8-5.8 0-2.7-1.3-5-4.3-5z' }],
        ['ellipse', { cx: 12, cy: 15.5, rx: 4.3, ry: 5.2, fill: '#fff' }],
        ['circle', { cx: 10.3, cy: 6, r: 1.2, fill: '#fff' }],
        ['circle', { cx: 13.7, cy: 6, r: 1.2, fill: '#fff' }],
        ['circle', { cx: 10.5, cy: 6.2, r: 0.6, fill: '#000' }],
        ['circle', { cx: 13.5, cy: 6.2, r: 0.6, fill: '#000' }],
        ['path', { d: 'M12 7.2l2.6 1.6L12 10.8 9.4 8.8z', fill: '#ffb23e' }],
        ['path', { d: 'M3.2 19.5l3.6-2.6 3.4 4.2c-.6 1.6-2.2 1.6-3.6 1.1-1.6-.6-3.7-1-3.4-2.7zM20.8 19.5l-3.6-2.6-3.4 4.2c.6 1.6 2.2 1.6 3.6 1.1 1.6-.6 3.7-1 3.4-2.7z', fill: '#ffb23e' }],
      ],
    ],
  };
  const logo = (system) => {
    const make = (tag, attributes) => {
      const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
      Object.entries(attributes).forEach(([k, v]) => node.setAttribute(k, v));
      return node;
    };
    const [label, shapes, box = '0 0 24 24'] = logos[system];
    const svg = make('svg', {
      viewBox: box,
      fill: 'currentColor',
      class: `logo ${system}`,
      role: 'img',
      'aria-label': label,
    });
    const title = make('title', {});
    title.textContent = label;
    svg.append(
      title,
      ...shapes.map(([tag, attributes, words]) => {
        const node = make(tag, attributes);
        if (words) node.textContent = words;
        return node;
      }),
    );
    return svg;
  };

  const find = (re) => assets.find((a) => re.test(a.name));
  // The installers offered for a system, the main one first. The visitor's
  // processor only says something about their own; any other gets x64.
  const offers = (system) => {
    const forArm = arm && system === os;
    // The Linux package of one kind for that processor.
    const linux = (re) =>
      assets.find(
        (a) => re.test(a.name) && archOf(a) === (forArm ? 'ARM64' : 'x64'),
      );
    const options = {
      android: [['Android (APK)', find(/\.apk$/i)]],
      ios: [['iPhone and iPad (IPA)', find(/\.ipa$/i)]],
      windows: [
        [forArm ? 'Windows (ARM64)' : 'Windows (64-bit)', find(forArm ? /windows-arm64/ : /windows-x64/)],
        [forArm ? 'Windows (64-bit)' : 'Windows (ARM64)', find(forArm ? /windows-x64/ : /windows-arm64/)],
      ],
      // Browsers cannot tell Apple silicon from Intel, so macOS gets the
      // universal disk image, with the Apple silicon one as the alternative.
      macos: [
        ['macOS', find(/macos-universal/)],
        ['macOS (Apple silicon only)', find(/macos-arm64/)],
      ],
      linux: [
        ['Linux (AppImage)', linux(/\.AppImage$/)],
        ['Linux (Flatpak)', linux(/\.flatpak$/)],
        ['Linux (.deb)', linux(/\.deb$/)],
        ['Linux (.rpm)', linux(/\.rpm$/)],
      ],
    }[system];
    return (options || []).filter(([, a]) => a);
  };

  const frag = document.createDocumentFragment();
  const link = (text, href, cls) => {
    const a = document.createElement('a');
    a.href = href;
    a.textContent = text;
    // They all leave the site, so they open in a new tab.
    a.target = '_blank';
    a.rel = 'noopener';
    if (cls) a.className = cls;
    return a;
  };

  // The buttons in the section about phones and tablets.
  document.querySelectorAll('[data-download]').forEach((slot) => {
    const system = slot.dataset.download;
    const asset = assets.find((a) => systemOf(a) === system);
    if (asset) {
      slot.replaceChildren(
        // Android's button is Google Play's, so the APK is a plain link.
        system === 'android'
          ? link('APK from GitHub', asset.url, 'how')
          : link('Download IPA', asset.url, 'button'),
      );
    } else {
      const soon = document.createElement('p');
      soon.className = 'soon';
      soon.textContent = 'Coming with the next release';
      slot.replaceChildren(soon);
    }
  });

  const primary = document.createElement('div');
  // Read out when choosing a system changes it.
  primary.setAttribute('aria-live', 'polite');
  const paragraph = (text) => {
    const p = document.createElement('p');
    p.className = 'meta';
    p.textContent = text;
    return p;
  };
  // Google Play's badge, as the page has it.
  const play = document.querySelector('[data-play]');
  const offer = (system) => {
    const [first, ...rest] = offers(system);
    if (system === 'android' && play) {
      const badge = play.cloneNode(true);
      badge.removeAttribute('data-play');
      primary.replaceChildren(badge);
      if (first) {
        const other = paragraph('');
        other.append(link('Or download the APK from GitHub', first[1].url));
        primary.append(other);
      }
    } else if (first) {
      primary.replaceChildren(
        link(`Download for ${first[0]}`, first[1].url, 'button'),
      );
      if (rest.length) {
        const others = paragraph('');
        rest.forEach(([label, a], i) => {
          if (i) others.append(' · ');
          others.append(link(label, a.url));
        });
        primary.append(others);
      }
    } else if (system === 'android' || system === 'ios') {
      const app = system === 'android' ? 'Android' : 'iPhone and iPad';
      primary.replaceChildren(
        paragraph(`The ${app} app is coming with the next release.`),
      );
    } else {
      primary.replaceChildren();
    }
  };
  offer(os);
  frag.append(primary);

  // Every file, behind a button.
  const all = document.createElement('div');
  all.className = 'all';
  const toggle = document.createElement('button');
  toggle.type = 'button';
  toggle.className = 'all-toggle';
  toggle.textContent = 'All downloads';
  toggle.setAttribute('aria-expanded', 'false');
  toggle.setAttribute('aria-controls', 'all-downloads');
  const list = document.createElement('ul');
  list.id = 'all-downloads';
  list.hidden = true;
  toggle.addEventListener('click', () => {
    list.hidden = !list.hidden;
    toggle.setAttribute('aria-expanded', String(!list.hidden));
  });
  let previous;
  sorted.forEach((a) => {
    const li = document.createElement('li');
    const system = systemOf(a);
    // Android and iOS make one group.
    const group = system === 'android' || system === 'ios' ? 'mobile' : system;
    if (previous !== undefined && group !== previous) {
      li.className = 'next-system';
    }
    previous = group;
    // Empty cells keep the columns lined up when a name says nothing.
    const arch = document.createElement('span');
    const architecture = archOf(a);
    if (architecture) {
      arch.className = 'badge';
      arch.textContent = architecture;
    }
    li.append(
      system ? logo(system) : document.createElement('span'),
      arch,
      link(a.name, a.url),
    );
    list.append(li);
  });
  all.append(toggle, list);
  frag.append(all);

  root.replaceChildren(frag);

  // The version, which leads to its notes, above the row of systems.
  const version = paragraph(release.notes ? '' : `Amped ${release.version}`);
  version.classList.add('version');
  if (release.notes) {
    version.append(link(`Amped ${release.version} release notes`, release.notes));
  }
  document.querySelector('.platforms')?.before(version);

  // The systems named above become buttons, now that there is something for
  // them to choose between.
  const pills = [...document.querySelectorAll('.platforms [data-system]')].map(
    (item) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.textContent = item.textContent;
      item.replaceChildren(button);
      item.classList.remove('yours');
      return [item.dataset.system, button];
    },
  );
  const press = (system) => {
    pills.forEach(([name, button]) => {
      button.setAttribute('aria-pressed', String(name === system));
    });
  };
  pills.forEach(([system, button]) => {
    button.addEventListener('click', () => {
      press(system);
      offer(system);
    });
  });
  document.querySelector('.platforms')?.classList.add('pickable');
  press(os);

  // Installing takes a few extra steps everywhere but on Linux, so downloading
  // for another system also shows them. The download itself carries on.
  document.addEventListener('click', (event) => {
    const a = event.target.closest('a');
    if (!a || !assets.some((asset) => asset.url === a.getAttribute('href'))) return;
    const system = systemOf({ name: a.href });
    const help = system && document.getElementById(`help-${system}`);
    if (help && !help.open) help.showModal();
  });
})();

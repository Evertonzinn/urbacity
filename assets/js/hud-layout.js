
    (() => {
      const top = document.getElementById('hudTop'), bot = document.getElementById('hudBottom');
      const fit = () => {
        const root = document.documentElement.style;
        if (top.offsetHeight) root.setProperty('--top', (top.getBoundingClientRect().bottom + 8) + 'px');
        if (bot.offsetHeight) root.setProperty('--bot', (window.innerHeight - bot.getBoundingClientRect().top + 8) + 'px');
      };
      const ro = new ResizeObserver(fit); ro.observe(top); ro.observe(bot);
      window.addEventListener('resize', fit); fit();
    })();
  
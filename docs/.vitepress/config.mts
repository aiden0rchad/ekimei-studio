import { defineConfig } from 'vitepress'

export default defineConfig({
  lang: 'en-GB',
  title: 'Ekimei Studio',
  titleTemplate: ':title | Ekimei Studio',
  description: 'Make Japanese station signs as magnets, on your Mac.',
  base: '/ekimei-studio/',
  cleanUrls: true,
  lastUpdated: true,
  srcExclude: ['specs/**', 'research/**'],
  sitemap: { hostname: 'https://aiden0rchad.github.io/ekimei-studio/' },
  head: [
    ['link', { rel: 'icon', type: 'image/png', href: '/ekimei-studio/icon.png' }],
    ['meta', { name: 'theme-color', content: '#2f2a7b' }],
    ['meta', { property: 'og:image', content: 'https://aiden0rchad.github.io/ekimei-studio/examples/looks.png' }],
  ],
  themeConfig: {
    logo: { src: '/icon.png', alt: '' },
    siteTitle: 'Ekimei Studio',
    nav: [
      { text: 'Install', link: '/getting-started' },
      { text: 'User guide', link: '/station' },
      { text: 'Examples', link: '/examples' },
      { text: 'Releases', link: '/releases/' },
    ],
    sidebar: [
      {
        text: 'Start here',
        items: [
          { text: 'Install and first magnet', link: '/getting-started' },
          { text: 'Examples', link: '/examples' },
        ],
      },
      {
        text: 'Make a sign',
        items: [
          { text: '1. Station', link: '/station' },
          { text: '2. Words', link: '/words' },
          { text: '3. Look', link: '/look' },
          { text: '4. Size', link: '/size' },
          { text: '5. Print', link: '/print' },
        ],
      },
      {
        text: 'Make several',
        items: [
          { text: 'My signs', link: '/my-signs' },
          { text: 'Print sheet', link: '/print-sheet' },
        ],
      },
      {
        text: 'Reference',
        items: [
          { text: 'Keyboard shortcuts', link: '/shortcuts' },
          { text: 'FAQ', link: '/faq' },
          { text: 'Troubleshooting', link: '/troubleshooting' },
          { text: 'Privacy and your files', link: '/privacy' },
          { text: 'Releases', link: '/releases/' },
          { text: 'Development', link: '/development' },
          { text: 'Third-party notices', link: '/THIRD_PARTY_NOTICES' },
        ],
      },
    ],
    search: { provider: 'local' },
    outline: { level: [2, 3], label: 'On this page' },
    editLink: { pattern: 'https://github.com/aiden0rchad/ekimei-studio/edit/main/docs/:path', text: 'Edit this page on GitHub' },
    lastUpdated: { text: 'Last updated', formatOptions: { dateStyle: 'medium' } },
    socialLinks: [{ icon: 'github', link: 'https://github.com/aiden0rchad/ekimei-studio' }],
    footer: {
      message: 'Free for noncommercial use · Unofficial, and not connected with any railway',
      copyright: 'Map outlines: 国土数値情報（行政区域データ）（国土交通省）を加工して作成',
    },
  },
})

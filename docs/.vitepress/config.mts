import { defineConfig } from 'vitepress'

// The site is served from https://<user>.github.io/<repository>/ : the deploy workflow passes the base path
// and the repository URL, so nothing here depends on the repository's name.
const base = process.env.DOCS_BASE ?? '/'
const repo = process.env.DOCS_REPO_URL ?? ''

export default defineConfig({
  lang: 'en',
  title: 'Linux on Intel Macs (2013–2015)',
  description:
    'Every problem found running Linux on Intel Macs of the 2013-2015 generation, its cause, and the fix: kernel ' +
    'patches, drivers and user services, with instructions to build everything yourself.',
  base,
  cleanUrls: true,
  lastUpdated: true,
  themeConfig: {
    nav: [
      { text: 'Guide', link: '/guide/introduction' },
      { text: 'Models', link: '/models/' },
      { text: 'Problems and fixes', link: '/problems/' },
      { text: 'Roadmap', link: '/roadmap' },
    ],
    sidebar: {
      '/guide/': [
        {
          text: 'Start here',
          items: [
            { text: 'Introduction', link: '/guide/introduction' },
            { text: 'Risks and disclaimer', link: '/guide/disclaimer' },
            { text: 'Where to start', link: '/guide/where-to-start' },
            { text: 'How this was made', link: '/guide/how-this-was-made' },
          ],
        },
        {
          text: 'Building it yourself',
          items: [
            { text: 'Overview', link: '/guide/build/' },
            { text: 'The kernel', link: '/guide/build/kernel' },
            { text: 'GNOME packages and TuneD', link: '/guide/build/gnome' },
          ],
        },
        {
          text: 'With an AI model',
          items: [{ text: 'Doing it with an AI model', link: '/guide/with-a-model' }],
        },
      ],
      '/models/': [
        {
          text: 'Models',
          items: [{ text: 'Supported models', link: '/models/' }],
        },
      ],
      '/problems/': [
        {
          text: 'Problems and fixes',
          items: [{ text: 'Overview', link: '/problems/' }],
        },
        {
          text: 'Sleep',
          items: [
            { text: 'Suspend and resume', link: '/problems/suspend-resume' },
            { text: 'Hibernation', link: '/problems/hibernation-wifi-resume' },
          ],
        },
        {
          text: 'Graphics',
          items: [
            { text: 'The two GPUs', link: '/problems/two-gpus' },
            { text: 'External displays', link: '/problems/external-displays' },
            { text: 'Boot picture and backlight', link: '/problems/boot-picture-backlight' },
          ],
        },
        {
          text: 'Power',
          items: [
            { text: 'Idle power', link: '/problems/idle-power' },
            { text: 'Battery and power profiles', link: '/problems/battery-power-profiles' },
          ],
        },
        {
          text: 'Sound and camera',
          items: [
            { text: 'Speakers and headphones', link: '/problems/speakers' },
            { text: 'Internal microphone', link: '/problems/microphone' },
            { text: 'Headset', link: '/problems/headset' },
            { text: 'Camera', link: '/problems/camera' },
          ],
        },
        {
          text: 'Radios',
          items: [
            { text: 'Wi-Fi', link: '/problems/wifi' },
            { text: 'Bluetooth', link: '/problems/bluetooth' },
          ],
        },
        {
          text: 'Desktop',
          items: [
            { text: 'GNOME fixes and additions', link: '/problems/desktop' },
          ],
        },
      ],
    },
    socialLinks: repo ? [{ icon: 'github', link: repo }] : [],
    search: { provider: 'local' },
    editLink: repo ? { pattern: `${repo}/edit/main/docs/:path` } : undefined,
    footer: {
      message:
        'Documentation: CC BY-SA 4.0. Code: GPL-2.0-or-later unless a file says otherwise. ' +
        'Not affiliated with Apple, Fedora or Red Hat. No warranty.',
    },
  },
})

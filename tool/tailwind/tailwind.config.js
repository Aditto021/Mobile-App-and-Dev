// Tailwind setup for the "Get feriWala" page (web/get.html).
// Rebuild web/get.css after editing get.html (run from the app folder):
//   npx tailwindcss@3.4.17 -c tool/tailwind/tailwind.config.js \
//     -i tool/tailwind/get.input.css -o web/get.css --minify
module.exports = {
  content: ['./web/get.html'],
  theme: {
    extend: {
      colors: {
        void: '#090812',
        card: '#1b192b',
        mint: '#34d399',
      },
      keyframes: {
        drift: {
          '0%, 100%': { transform: 'translate3d(0, 0, 0) scale(1)' },
          '33%': { transform: 'translate3d(6%, -4%, 0) scale(1.12)' },
          '66%': { transform: 'translate3d(-5%, 5%, 0) scale(0.94)' },
        },
        twinkle: {
          '0%, 100%': { opacity: '0.35' },
          '50%': { opacity: '1' },
        },
        stars: {
          from: { transform: 'translate3d(0, 0, 0)' },
          to: { transform: 'translate3d(0, -50%, 0)' },
        },
        shoot: {
          '0%': { transform: 'rotate(-35deg) translateX(0)', opacity: '0' },
          '4%': { opacity: '1' },
          '12%': { transform: 'rotate(-35deg) translateX(-130vmax)', opacity: '0' },
          '100%': { transform: 'rotate(-35deg) translateX(-130vmax)', opacity: '0' },
        },
        rise: {
          from: { opacity: '0', transform: 'translateY(14px)' },
          to: { opacity: '1', transform: 'translateY(0)' },
        },
        float: {
          '0%, 100%': { transform: 'translateY(0)' },
          '50%': { transform: 'translateY(-6px)' },
        },
      },
      animation: {
        drift: 'drift 26s ease-in-out infinite',
        'drift-slow': 'drift 38s ease-in-out infinite reverse',
        twinkle: 'twinkle 4s ease-in-out infinite',
        'twinkle-slow': 'twinkle 7s ease-in-out infinite',
        stars: 'stars 120s linear infinite',
        'stars-fast': 'stars 70s linear infinite',
        shoot: 'shoot 9s ease-out infinite',
        rise: 'rise 0.7s cubic-bezier(0.2, 0.8, 0.2, 1) both',
        float: 'float 5s ease-in-out infinite',
      },
    },
  },
  plugins: [],
};

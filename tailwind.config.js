/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ["./force-app/main/default/lwc/**/*.{html,js}"],
  theme: {
    extend: {},
  },
  plugins: [],
  // Important for LWC Shadow DOM compatibility
  important: true,
};
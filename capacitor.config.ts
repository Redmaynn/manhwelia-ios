import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.manhwelia.reader',
  appName: 'Manhwelia',
  webDir: 'www',
  server: {
    url: 'https://manhwelia.com',
    cleartext: false,
  },
};

export default config;

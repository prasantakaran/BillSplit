import { createRequire } from 'node:module';
import { join } from 'node:path';
import { Firestore } from '@google-cloud/firestore';
import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import { GoogleAuth, OAuth2Client } from 'google-auth-library';

const projectId = 'billsplit-efe83';

// An unattended server can use Application Default Credentials. For this
// workstation, let the already signed-in Firebase CLI refresh its own session.
// Never copy credentials to the repository or expose them to the Flutter app.
export async function connect() {
  if (process.env.FIRESTORE_EMULATOR_HOST) {
    throw new Error('Refusing to send real notifications from emulator data');
  }
  const lib = process.env.BILLSPLIT_CLI_LIB;
  let credential;
  let auth;
  if (lib) {
    const require = createRequire(import.meta.url);
    const cli = require(join(lib, 'auth'));
    const api = require(join(lib, 'apiv2'));
    const account = () => cli.getProjectDefaultAccount(process.cwd());
    const options = { project: projectId, projectId, nonInteractive: true };
    if (!account()) throw new Error('Sign in using firebase login');
    cli.setActiveAccount(options, account());
    await require(join(lib, 'requireAuth')).requireAuth(options);
    const client = new OAuth2Client();
    client.refreshHandler = async () => {
      const access_token = await api.getAccessToken();
      const expiry_date = account().tokens.expires_at || Date.now() + 300000;
      return { access_token, expiry_date };
    };
    auth = new GoogleAuth({ projectId, authClient: client });
    credential = {
      async getAccessToken() {
        const result = await client.refreshHandler();
        return {
          access_token: result.access_token,
          expires_in: Math.max(1, Math.floor((result.expiry_date - Date.now()) / 1000)),
        };
      },
    };
  } else {
    credential = applicationDefault();
  }
  const db = new Firestore({ projectId, ...(auth && { auth }) });
  const app = initializeApp({ projectId, credential });
  const messaging = getMessaging(app);
  return { db, send: message => messaging.send(message) };
}

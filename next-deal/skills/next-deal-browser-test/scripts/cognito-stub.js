// In-page Cognito stub for `agent-browser eval`. Answers Amplify's Cognito
// calls by their x-amz-target, so flows that would change a real account
// (sign up, confirm, reset or change password) never reach the user pool.
//
// Usage (from the shell, after sourcing ab-helpers.sh):
//   cognito_stub '{"SignUp":{"body":{"UserConfirmed":false,"UserSub":"stub-sub"},"delay":1500},
//                  "ConfirmSignUp":{"error":"CodeMismatchException","message":"Invalid code"}}'
//   ... do the action ...
//   cognito_log        # what the stub answered, blocked or let through
//
// Map: short target name (after "AWSCognitoIdentityProviderService.") -> one of
//   {"body": {...}, "delay": ms}                      200 with that JSON body
//   {"error": "<Code>", "message": "...", "status": 400, "delay": ms}
//   "pass"                                            send it to the real pool
// Targets not in the map: the ones that change an account are blocked with a
// 400 StubMissing error (fail safe); all others (sign-in, token refresh,
// GetUser, sign-out) go to the real pool and are logged as "passed".
//
// The stub lives in the page: a full load (open, reload, typed URL) removes
// it. Install it again after every full load; client-side navigation keeps it.
// Re-installing replaces the map and keeps the log.
(() => {
  const stubs = __STUBS__;
  const PREFIX = 'AWSCognitoIdentityProviderService.';
  const WRITES = [
    'SignUp', 'ConfirmSignUp', 'ResendConfirmationCode', 'ForgotPassword',
    'ConfirmForgotPassword', 'ChangePassword', 'UpdateUserAttributes',
    'VerifyUserAttribute', 'DeleteUser', 'DeleteUserAttributes',
    'SetUserMFAPreference', 'AssociateSoftwareToken', 'VerifySoftwareToken',
  ];
  const state = (window.__cognitoStub ||= { realFetch: window.fetch.bind(window), log: [] });
  state.stubs = stubs;

  const urlOf = input => String(input instanceof Request ? input.url : input);
  const targetOf = (input, init) => {
    const h = init?.headers ?? (input instanceof Request ? input.headers : undefined);
    if (!h) return '';
    if (h instanceof Headers) return h.get('x-amz-target') || '';
    const pairs = Array.isArray(h) ? h : Object.entries(h);
    const hit = pairs.find(([k]) => k.toLowerCase() === 'x-amz-target');
    return hit ? String(hit[1]) : '';
  };
  const reply = (status, body, code) =>
    new Response(JSON.stringify(body), {
      status,
      headers: {
        'content-type': 'application/x-amz-json-1.1',
        'x-amzn-requestid': 'cognito-stub',
        ...(code ? { 'x-amzn-errortype': code } : {}),
      },
    });

  window.fetch = async (input, init) => {
    const url = urlOf(input);
    const full = targetOf(input, init);
    if (!url.includes('cognito-idp.') || !full.startsWith(PREFIX)) return state.realFetch(input, init);
    const target = full.slice(PREFIX.length);
    const rule = state.stubs[target];
    const at = new Date().toISOString().slice(11, 23);
    if (rule === 'pass' || (!rule && !WRITES.includes(target))) {
      state.log.push({ at, target, result: 'passed (real)' });
      return state.realFetch(input, init);
    }
    if (!rule) {
      state.log.push({ at, target, result: 'blocked (no stub)' });
      return reply(400, { __type: 'StubMissing', message: `No stub for ${target}` }, 'StubMissing');
    }
    if (rule.delay) await new Promise(r => setTimeout(r, rule.delay));
    if (rule.error) {
      state.log.push({ at, target, result: `stubbed error ${rule.error}` });
      return reply(rule.status || 400, { __type: rule.error, message: rule.message || rule.error }, rule.error);
    }
    state.log.push({ at, target, result: 'stubbed 200' });
    return reply(200, rule.body ?? {});
  };
  return 'cognito stub installed: ' + Object.keys(stubs).join(', ');
})()

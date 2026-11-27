import { Router, type RequestHandler } from 'express';
import { authenticate } from '../../middlewares/auth.js';
import { validate } from '../../middlewares/validate.js';
import * as c from './auth.controller.js';
import { loginBody, refreshBody, registerBody } from './auth.schemas.js';

export function authRoutes(limiters: { auth: RequestHandler; login: RequestHandler }): Router {
  const r = Router();
  r.post('/register', limiters.auth, validate({ body: registerBody }), c.register);
  r.post('/login', limiters.auth, validate({ body: loginBody }), limiters.login, c.login);
  r.post('/refresh', limiters.auth, validate({ body: refreshBody }), c.refresh);
  r.post('/logout', validate({ body: refreshBody }), c.logout);
  r.post('/logout-all', authenticate, c.logoutAll);
  r.get('/me', authenticate, c.me);
  return r;
}

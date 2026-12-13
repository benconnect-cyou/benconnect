const appDb = db.getSiblingDB('grouply');
appDb.createUser({
  user: 'benconnect_app',
  pwd: process.env.MONGO_APP_PASSWORD,
  roles: [{role: 'readWrite', db: 'grouply'}],
});

import unittest
from unittest.mock import patch

import mongomock
from werkzeug.security import generate_password_hash

import app as app_module


class FlutterWebSessionTests(unittest.TestCase):
    def setUp(self):
        self.db = mongomock.MongoClient().test
        self.db.users.insert_one({
            'username': 'web-test',
            'role': 'user',
            'school': '',
            'banned': 0,
            'password_hash': generate_password_hash('test-only-password'),
        })
        self.patch = patch.object(app_module, 'get_db', return_value=self.db)
        self.patch.start()
        self.addCleanup(self.patch.stop)
        self.client = app_module.app.test_client()

    def test_web_login_uses_cookie_without_browser_token(self):
        response = self.client.post('/api/login', json={
            'username': 'web-test', 'password': 'test-only-password',
        }, headers={'X-BenConnect-Client': 'web'})
        self.assertEqual(response.status_code, 200)
        self.assertNotIn('token', response.get_json())
        self.assertTrue(response.headers.get('Set-Cookie'))
        self.assertEqual(self.db.api_tokens.count_documents({}), 0)
        self.assertEqual(self.client.get('/api/me').status_code, 200)

    def test_cookie_write_rejects_missing_or_foreign_origin(self):
        self.client.post('/api/login', json={
            'username': 'web-test', 'password': 'test-only-password',
        }, headers={'X-BenConnect-Client': 'web'})
        for headers in ({}, {'Origin': 'https://other.example'}):
            response = self.client.post('/api/logout', json={}, headers=headers)
            self.assertEqual(response.status_code, 403)
            self.assertEqual(response.get_json()['error'], 'invalid_origin')
        response = self.client.post('/api/logout', json={}, headers={
            'Origin': 'http://localhost',
        })
        self.assertEqual(response.status_code, 200)

    def test_native_login_still_returns_bearer_token(self):
        response = self.client.post('/api/login', json={
            'username': 'web-test', 'password': 'test-only-password',
        })
        self.assertEqual(response.status_code, 200)
        self.assertIn('token', response.get_json())
        self.assertEqual(self.db.api_tokens.count_documents({}), 1)


if __name__ == '__main__':
    unittest.main()

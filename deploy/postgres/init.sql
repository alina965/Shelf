-- Run by the official PostgreSQL image when it initializes an empty volume.
\getenv user_password USER_DB_PASSWORD
\getenv catalog_password CATALOG_DB_PASSWORD
\getenv collection_password COLLECTION_DB_PASSWORD
\getenv community_password COMMUNITY_DB_PASSWORD
\getenv moderation_password MODERATION_DB_PASSWORD
\getenv messaging_password MESSAGING_DB_PASSWORD

CREATE TEMP TABLE shelf_database (db_name text, role_name text, role_password text);

INSERT INTO shelf_database VALUES
    ('user_db', 'shelf_user', :'user_password'),
    ('catalog_db', 'shelf_catalog', :'catalog_password'),
    ('collection_db', 'shelf_collection', :'collection_password'),
    ('community_db', 'shelf_community', :'community_password'),
    ('moderation_db', 'shelf_moderation', :'moderation_password');

INSERT INTO shelf_database
SELECT 'messaging_db', 'shelf_messaging', :'messaging_password'
WHERE :'messaging_password' <> '';

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', role_name, role_password)
FROM shelf_database
\gexec

-- Each application can run its own migrations as owner of its own database.
SELECT format('CREATE DATABASE %I OWNER %I', db_name, role_name)
FROM shelf_database
\gexec

SELECT format('REVOKE ALL PRIVILEGES ON DATABASE %I FROM PUBLIC', db_name)
FROM shelf_database
\gexec

REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
REVOKE CONNECT ON DATABASE template1 FROM PUBLIC;

BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "access_group" ADD COLUMN "creationDigest" text;
CREATE UNIQUE INDEX "access_group__creationDigest__unique_idx" ON "access_group" USING btree ("creationDigest");
--
-- ACTION ALTER TABLE
--
ALTER TABLE "access_group_manager" ADD COLUMN "addedIdentityId" bigint;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "access_group_member" ADD COLUMN "addedIdentityId" bigint;
--
-- ACTION CREATE TABLE
--
CREATE TABLE "access_group_search_window" (
    "id" bigserial PRIMARY KEY,
    "accountId" bigint NOT NULL,
    "admitted" json NOT NULL,
    "lastSearch" timestamp without time zone NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "access_group_search_window__accountId__unique_idx" ON "access_group_search_window" USING btree ("accountId");
CREATE INDEX "access_group_search_expiry_idx" ON "access_group_search_window" USING btree ("lastSearch");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "access_group_session" (
    "id" bigserial PRIMARY KEY,
    "sessionId" bigint NOT NULL,
    "secret" bytea NOT NULL,
    "revision" bigint NOT NULL DEFAULT 0
);

-- Indexes
CREATE UNIQUE INDEX "access_group_session__sessionId__unique_idx" ON "access_group_session" USING btree ("sessionId");

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "access_group_manager"
    ADD CONSTRAINT "access_group_manager_fk_2"
    FOREIGN KEY("addedIdentityId")
    REFERENCES "esi_identity"("id")
    ON DELETE SET NULL
    ON UPDATE NO ACTION;
--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "access_group_member"
    ADD CONSTRAINT "access_group_member_fk_2"
    FOREIGN KEY("addedIdentityId")
    REFERENCES "esi_identity"("id")
    ON DELETE SET NULL
    ON UPDATE NO ACTION;
--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "access_group_search_window"
    ADD CONSTRAINT "access_group_search_window_fk_0"
    FOREIGN KEY("accountId")
    REFERENCES "member_account"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "access_group_session"
    ADD CONSTRAINT "access_group_session_fk_0"
    FOREIGN KEY("sessionId")
    REFERENCES "esi_session"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261215160331059-corp-groups-access', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261215160331059-corp-groups-access', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();


COMMIT;

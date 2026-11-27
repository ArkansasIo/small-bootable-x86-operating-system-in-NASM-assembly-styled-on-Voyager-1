-- Run once as a MySQL administrator after replacing CHANGE_ME_LOCALLY.
CREATE DATABASE IF NOT EXISTS voyager_flight
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE USER IF NOT EXISTS 'voyager_app'@'localhost'
  IDENTIFIED BY 'CHANGE_ME_LOCALLY';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, INDEX, REFERENCES
  ON voyager_flight.* TO 'voyager_app'@'localhost';

USE voyager_flight;

CREATE TABLE IF NOT EXISTS subsystems (
  system_code VARCHAR(12) PRIMARY KEY,
  display_name VARCHAR(80) NOT NULL,
  state ENUM('READY', 'DEGRADED', 'OFFLINE') NOT NULL DEFAULT 'READY',
  mode VARCHAR(32) NOT NULL DEFAULT 'NOMINAL',
  command_count BIGINT UNSIGNED NOT NULL DEFAULT 0,
  last_error VARCHAR(255) NULL,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS telemetry_records (
  record_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  system_code VARCHAR(12) NOT NULL,
  parameter_name VARCHAR(64) NOT NULL,
  value_text VARCHAR(255) NOT NULL,
  units VARCHAR(32) NOT NULL DEFAULT '',
  quality ENUM('GOOD', 'SIMULATED', 'STALE', 'INVALID') NOT NULL DEFAULT 'SIMULATED',
  source VARCHAR(64) NOT NULL DEFAULT 'ground-control-simulator',
  recorded_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  INDEX idx_telemetry_time (recorded_at),
  INDEX idx_telemetry_system_time (system_code, recorded_at),
  CONSTRAINT fk_telemetry_system FOREIGN KEY (system_code)
    REFERENCES subsystems(system_code) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS command_records (
  command_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  system_code VARCHAR(12) NOT NULL,
  command_name VARCHAR(48) NOT NULL,
  parameters JSON NOT NULL,
  operator_name VARCHAR(80) NOT NULL DEFAULT 'local-operator',
  command_state ENUM('ACCEPTED', 'EXECUTED', 'REJECTED', 'FAILED') NOT NULL,
  result_text VARCHAR(255) NOT NULL,
  issued_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  completed_at TIMESTAMP(3) NULL,
  INDEX idx_commands_time (issued_at),
  INDEX idx_commands_system_time (system_code, issued_at),
  CONSTRAINT fk_command_system FOREIGN KEY (system_code)
    REFERENCES subsystems(system_code) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS navigation_solutions (
  solution_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  reference_frame VARCHAR(32) NOT NULL DEFAULT 'SIMULATED_HELIOCENTRIC',
  position_x_km DECIMAL(16,3) NOT NULL,
  position_y_km DECIMAL(16,3) NOT NULL,
  position_z_km DECIMAL(16,3) NOT NULL,
  velocity_x_km_s DECIMAL(12,6) NOT NULL,
  velocity_y_km_s DECIMAL(12,6) NOT NULL,
  velocity_z_km_s DECIMAL(12,6) NOT NULL,
  attitude_qw DECIMAL(10,7) NOT NULL,
  attitude_qx DECIMAL(10,7) NOT NULL,
  attitude_qy DECIMAL(10,7) NOT NULL,
  attitude_qz DECIMAL(10,7) NOT NULL,
  quality ENUM('GOOD', 'DEGRADED', 'INVALID') NOT NULL DEFAULT 'GOOD',
  source VARCHAR(64) NOT NULL DEFAULT 'simulated-star-tracker',
  solved_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  INDEX idx_navigation_time (solved_at)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS event_records (
  event_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  system_code VARCHAR(12) NOT NULL,
  severity ENUM('INFO', 'NOTICE', 'WARNING', 'ERROR') NOT NULL DEFAULT 'INFO',
  event_code VARCHAR(48) NOT NULL,
  message VARCHAR(255) NOT NULL,
  details JSON NOT NULL,
  occurred_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  INDEX idx_events_time (occurred_at),
  INDEX idx_events_system_time (system_code, occurred_at),
  CONSTRAINT fk_event_system FOREIGN KEY (system_code)
    REFERENCES subsystems(system_code) ON DELETE RESTRICT
) ENGINE=InnoDB;

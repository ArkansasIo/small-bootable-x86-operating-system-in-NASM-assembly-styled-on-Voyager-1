USE voyager_flight;

INSERT IGNORE INTO subsystems (system_code, display_name, state, mode) VALUES
  ('CCS', 'Command Computer System', 'READY', 'SEQUENCE_READY'),
  ('FDS', 'Flight Data System', 'READY', 'TELEMETRY'),
  ('AACS', 'Attitude and Articulation Control', 'READY', 'TRACK'),
  ('RTG', 'Radioisotope Power Model', 'READY', 'SIMULATED'),
  ('NAV', 'Navigation Solution Service', 'READY', 'SIMULATED');

INSERT INTO navigation_solutions (
  reference_frame, position_x_km, position_y_km, position_z_km,
  velocity_x_km_s, velocity_y_km_s, velocity_z_km_s,
  attitude_qw, attitude_qx, attitude_qy, attitude_qz, quality, source
)
SELECT 'SIMULATED_HELIOCENTRIC', 1.8e10, -2.1e10, 8.0e9,
       9.2, 11.1, -2.4, 1.0, 0.0, 0.0, 0.0, 'GOOD', 'seeded-demo-state'
WHERE NOT EXISTS (SELECT 1 FROM navigation_solutions);

INSERT INTO telemetry_records (system_code, parameter_name, value_text, units, quality)
SELECT 'RTG', 'electrical_power', '470', 'W', 'SIMULATED'
WHERE NOT EXISTS (
  SELECT 1 FROM telemetry_records WHERE system_code = 'RTG' AND parameter_name = 'electrical_power'
);

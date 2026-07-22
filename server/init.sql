CREATE TABLE IF NOT EXISTS devices (
    id CHAR(36) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    platform TEXT,
    created_at VARCHAR(35) NOT NULL,
    updated_at VARCHAR(35) NOT NULL,
    INDEX idx_devices_updated (updated_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS locations (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    device_id CHAR(36) NOT NULL,
    latitude DOUBLE NOT NULL,
    longitude DOUBLE NOT NULL,
    accuracy DOUBLE,
    altitude DOUBLE,
    heading DOUBLE,
    speed DOUBLE,
    battery_level DOUBLE,
    captured_at VARCHAR(35) NOT NULL,
    received_at VARCHAR(35) NOT NULL,
    CONSTRAINT fk_locations_device FOREIGN KEY (device_id)
        REFERENCES devices(id) ON DELETE CASCADE,
    INDEX idx_locations_device_received (device_id, received_at, id),
    INDEX idx_locations_received (received_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS settings (
    `key` VARCHAR(255) PRIMARY KEY,
    value TEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE devices MODIFY COLUMN platform TEXT NULL;

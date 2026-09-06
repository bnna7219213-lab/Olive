package com.gamelive;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EnableScheduling
public class GameLiveApplication {
    public static void main(String[] args) {
        SpringApplication.run(GameLiveApplication.class, args);
    }
}

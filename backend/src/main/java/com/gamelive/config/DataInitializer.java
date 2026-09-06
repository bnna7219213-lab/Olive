package com.gamelive.config;

import com.gamelive.entity.Gift;
import com.gamelive.repository.GiftRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.List;

/**
 * 数据初始化器
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class DataInitializer implements CommandLineRunner {

    private final GiftRepository giftRepository;

    @Override
    public void run(String... args) {
        // 初始化礼物数据
        if (giftRepository.count() == 0) {
            List<Gift> gifts = Arrays.asList(
                Gift.builder()
                    .giftId("gift_heart")
                    .name("爱心")
                    .price(10)
                    .diamonds(1)
                    .icon("/icons/gift_heart.png")
                    .type(Gift.GiftType.NORMAL)
                    .isActive(true)
                    .sortOrder(1)
                    .build(),
                Gift.builder()
                    .giftId("gift_rose")
                    .name("玫瑰")
                    .price(50)
                    .diamonds(5)
                    .icon("/icons/gift_rose.png")
                    .type(Gift.GiftType.NORMAL)
                    .isActive(true)
                    .sortOrder(2)
                    .build(),
                Gift.builder()
                    .giftId("gift_car")
                    .name("跑车")
                    .price(500)
                    .diamonds(50)
                    .icon("/icons/gift_car.png")
                    .animationUrl("/animations/car.json")
                    .type(Gift.GiftType.PREMIUM)
                    .isActive(true)
                    .sortOrder(3)
                    .build(),
                Gift.builder()
                    .giftId("gift_rocket")
                    .name("火箭")
                    .price(1000)
                    .diamonds(100)
                    .icon("/icons/gift_rocket.png")
                    .animationUrl("/animations/rocket.json")
                    .type(Gift.GiftType.SPECIAL)
                    .isActive(true)
                    .sortOrder(4)
                    .build(),
                Gift.builder()
                    .giftId("gift_crown")
                    .name("皇冠")
                    .price(2000)
                    .diamonds(200)
                    .icon("/icons/gift_crown.png")
                    .animationUrl("/animations/crown.json")
                    .type(Gift.GiftType.PREMIUM)
                    .isActive(true)
                    .sortOrder(5)
                    .build(),
                Gift.builder()
                    .giftId("gift_plane")
                    .name("飞机")
                    .price(5000)
                    .diamonds(500)
                    .icon("/icons/gift_plane.png")
                    .animationUrl("/animations/plane.json")
                    .type(Gift.GiftType.SPECIAL)
                    .isActive(true)
                    .sortOrder(6)
                    .build(),
                Gift.builder()
                    .giftId("gift_island")
                    .name("岛屿")
                    .price(10000)
                    .diamonds(1000)
                    .icon("/icons/gift_island.png")
                    .animationUrl("/animations/island.json")
                    .type(Gift.GiftType.LIMITED)
                    .isActive(true)
                    .sortOrder(7)
                    .build()
            );

            giftRepository.saveAll(gifts);
            log.info("Initialized {} gifts", gifts.size());
        }
    }
}

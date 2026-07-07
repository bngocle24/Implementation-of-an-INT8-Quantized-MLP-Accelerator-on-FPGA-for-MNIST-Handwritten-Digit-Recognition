#include <stdio.h>
#include "system.h"
#include "io.h"
#include "test_images.h"

#define TINML_BASE TINYML_AVALON_0_BASE
#define SWITCHES_BASE SWITCHES_0_BASE
#define RED_LEDS_BASE RED_LEDS_0_BASE
#define HEX_BASE HEX_0_BASE

#define REG_PIXEL   0
#define REG_CTRL    1
#define REG_STATUS  1

int main(void)
{
    printf("========================================\n");
    printf(" MNIST MLP DU DOAN - NIOS II\n");
    printf(" SO ANH TEST     = %d\n", NUM_TEST_IMAGES);
    printf(" MLP_SHIFT       = %d\n", MLP_SHIFT);
    printf("========================================\n\n");

    unsigned int led_status = 0;


    printf(">> DANG KHOI TAO TRANG THAI LED CHO 10 ANH...\n");
    for (int i = 0; i < NUM_TEST_IMAGES; i++)
    {
        const uint8_t *pixels = test_images[i];
        uint8_t true_lbl = true_labels[i];

        IOWR(TINML_BASE, REG_CTRL, 0x02);

        for (int j = 0; j < 784; j++) {
            IOWR(TINML_BASE, REG_PIXEL, (alt_u32)pixels[j]);
        }

        IOWR(TINML_BASE, REG_CTRL, 0x01);

        while ((IORD(TINML_BASE, REG_STATUS) & 0x01) == 0);

        alt_u32 result = IORD(TINML_BASE, REG_PIXEL);
        alt_u8  pred   = (alt_u8)(result & 0x0F);

        if (pred == true_lbl)
            led_status &= ~(1u << i);
        else
            led_status |=  (1u << i);

        printf("ANH %d (index %d) - THAT: %d | DU DOAN: %d %s\n",
               i, test_indices[i], true_lbl, pred,
               (pred == true_lbl) ? "<OK>" : "<SAI>");
    }

    IOWR(RED_LEDS_BASE, 0, led_status);

    printf("\n>> HE THONG SAN SANG. BAT SW0..SW9 DE TEST ANH TUONG UNG.\n\n");


    unsigned int prev_sw = 0;

    while (1)
    {
        unsigned int sw = IORD(SWITCHES_BASE, 0) & 0x03FF;

        if (sw != prev_sw && sw != 0)
        {
            int i = 0;
            while (((sw >> i) & 1) == 0) i++;

            const uint8_t *pixels = test_images[i];
            uint8_t true_lbl = true_labels[i];


            IOWR(TINML_BASE, REG_CTRL, 0x02);
            for (int j = 0; j < 784; j++) {
                IOWR(TINML_BASE, REG_PIXEL, (alt_u32)pixels[j]);
            }
            IOWR(TINML_BASE, REG_CTRL, 0x01);

            while ((IORD(TINML_BASE, REG_STATUS) & 0x01) == 0);

            alt_u32 result = IORD(TINML_BASE, REG_PIXEL);
            alt_u8  pred   = (alt_u8)(result & 0x0F);


            IOWR(HEX_BASE, 0, pred);
            IOWR(HEX_BASE, 2, true_lbl);


            if (pred == true_lbl)
                led_status &= ~(1u << i);
            else
                led_status |=  (1u << i);

            IOWR(RED_LEDS_BASE, 0, led_status);


            printf("SW%d ON -> ANH %d - THAT: %d | DU DOAN: %d %s\n",
                   i, i, true_lbl, pred,
                   (pred == true_lbl) ? "<OK>" : "<SAI>");
        }

        prev_sw = sw;
    }

    return 0;
}

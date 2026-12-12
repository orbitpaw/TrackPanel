// Structures C du framework privé MultitouchSupport.
// Apple ne les documente pas : elles ont été reconstituées par la communauté.
// On les déclare en C pour être sûr que la disposition en mémoire soit exacte (96 octets).

#ifndef TrackPanel_Bridging_Header_h
#define TrackPanel_Bridging_Header_h

#include <stdint.h>

typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, vitesse; } MTVecteur;

typedef struct {
    int32_t   image;            // numéro de l'image
    double    horodatage;       // en secondes
    int32_t   identifiant;      // reste le même tant que le doigt est posé
    int32_t   etat;             // 4 = vient de se poser, 5 = posé, 6 = se lève...
    int32_t   doigt;
    int32_t   main;
    MTVecteur normalise;        // x, y entre 0 et 1 (origine en bas à gauche)
    float     pression;
    int32_t   inconnu1;
    float     angle, grandAxe, petitAxe;
    MTVecteur absolu;           // en millimètres
    int32_t   inconnu2, inconnu3;
    float     densite;
} MTContact;

#endif

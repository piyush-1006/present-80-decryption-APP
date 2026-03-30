#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <string>
#include <vector>
#include <sstream>
#include <iomanip>

using namespace std;

// --- YOUR PRESENT-80 DECRYPTION LOGIC ---

uint8_t decryptsbox[16] = {
        0x5,0xE,0xF,0x8,
        0xC,0x1,0x2,0xD,
        0xB,0x4,0x6,0x3,
        0x0,0x7,0x9,0xA
};

uint8_t sbox[16] = {
        0xC,0x5,0x6,0xB,
        0x9,0x0,0xA,0xD,
        0x3,0xE,0xF,0x8,
        0x4,0x7,0x1,0x2
};

// Key Generation Helpers
void rot1(uint8_t key[10]){
    uint8_t msb=(key[0]&0x80)>>7;
    for (int i = 0; i < 9; i++) key[i]=key[i]<<1|key[i+1]>>7;
    key[9]=(key[9]<<1)|msb;
}

void rotate61(uint8_t key[10]){
    for (int i = 0; i < 61; i++) rot1(key);
}

void XORfunc(uint8_t key[10],uint8_t y){
    if ((y)%2==0) key[7]=key[7]^((y)>>1);
    else { key[7]=key[7]^(((y)-1)>>1); key[8]=key[8]^128; }
}

void Sfunc(uint8_t key[10]) {
    uint8_t upper = key[0] >> 4;
    uint8_t lower = key[0] & 0x0F;
    upper = sbox[upper];
    key[0] = (upper << 4) | lower;
}

// Decryption Layers
void decryptSfunc(uint8_t layer[8], int i) {
    uint8_t upper = layer[i] >> 4;
    uint8_t lower = layer[i] & 0x0F;
    upper = decryptsbox[upper];
    lower = decryptsbox[lower];
    layer[i] = (upper << 4) | lower;
}

void XORAll(uint8_t layer[8], uint8_t roundkey[10]){
    for (int i = 0; i < 8; i++) layer[i] = layer[i] ^ roundkey[i];
}

void decryptS_16boxes(uint8_t layer[8]){
    for (int i = 0; i < 8; i++) decryptSfunc(layer, i);
}

void decryptP_layer(uint8_t layer[8]){
    uint8_t state[8];
    uint8_t temp2[8]={0,0,0,0,0,0,0,0};
    for (int i = 0; i < 8; i++) state[i]=layer[i];

    for (int j = 0; j < 64; j++) {
        uint8_t bit, bit2, y;
        if (j == 63) y = 63;
        else y = (j * 4) % 63;
        uint8_t q=y/8;
        uint8_t z=y%8;
        uint8_t h=j/8;
        uint8_t m=(j%8);
        bit=(state[h]>>(7-m))&1;
        bit2=bit<<(7-z);
        temp2[q]=temp2[q]|bit2;
    }
    for (int i = 0; i < 8; i++) layer[i]=temp2[i];
}

// --- THE BRIDGE INTERFACE ---

extern "C" __attribute__((visibility("default"))) __attribute__((used))
const char* decrypt_present_qr(const char* ciphertext_hex, const char* masterkey_hex) {

    // 1. Convert Ciphertext HEX String (16 chars)
    uint8_t layer[8] = {0};
    for (int i = 0; i < 8; i++) {
        string byteString = string(ciphertext_hex).substr(i * 2, 2);
        layer[i] = (uint8_t) strtol(byteString.c_str(), NULL, 16);
    }

    // 2. Convert Master Key HEX String (20 chars) from Input
    uint8_t masterkey[10] = {0};
    for (int i = 0; i < 10; i++) {
        string keyByte = string(masterkey_hex).substr(i * 2, 2);
        masterkey[i] = (uint8_t) strtol(keyByte.c_str(), NULL, 16);
    }

    // 3. Generate Key Register using the NEW Master Key
    uint8_t KeyRegister[32][10];
    uint8_t tempKey[10];
    for(int i=0; i<10; i++) {
        tempKey[i] = masterkey[i];
        KeyRegister[0][i] = masterkey[i];
    }
    for(int i=0; i<31; i++) {
        rotate61(tempKey);
        Sfunc(tempKey);
        XORfunc(tempKey, i+1);
        for(int j=0; j<10; j++) KeyRegister[i+1][j] = tempKey[j];
    }

    // 4. Perform Decryption (31 rounds + Round 0)
    for (int i = 0; i < 31; i++) {
        uint8_t roundkey[10];
        for (int j = 0; j < 10; j++) roundkey[j] = KeyRegister[31-i][j];
        XORAll(layer, roundkey);
        decryptP_layer(layer);
        decryptS_16boxes(layer);
    }
    uint8_t round0key[10];
    for (int j = 0; j < 10; j++) round0key[j] = KeyRegister[0][j];
    XORAll(layer, round0key);

    // 5. Convert to String
    stringstream ss;
    for(int i=0; i<8; i++) ss << hex << setw(2) << setfill('0') << (int)layer[i];
    return strdup(ss.str().c_str());
}
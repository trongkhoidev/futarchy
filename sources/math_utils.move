module futarchy_addr::math_utils {
    /// Fixed point scale: 10^12
    const SCALE: u128 = 1000000000000;
    const HALF_SCALE: u128 = 500000000000;

    struct I128 has copy, drop, store {
        value: u128,
        negative: bool
    }

    public fun new_i128(value: u128, negative: bool): I128 {
        I128 { value, negative }
    }

    public fun i128_value(x: I128): u128 { x.value }
    public fun i128_negative(x: I128): bool { x.negative }

    /// Converts a vector of 32 bytes to an address.
    public fun vector_to_address(bytes: vector<u8>): address {
        use aptos_framework::from_bcs;
        from_bcs::to_address(bytes)
    }

    /// Converts a vector of 8 bytes to a u64.
    public fun vector_to_u64(bytes: vector<u8>): u64 {
        use aptos_framework::from_bcs;
        from_bcs::to_u64(bytes)
    }

    /// Converts a vector of 16 bytes to a u128.
    public fun vector_to_u128(bytes: vector<u8>): u128 {
        use aptos_framework::from_bcs;
        from_bcs::to_u128(bytes)
    }

    /// Converts an address to a vector of 32 bytes.
    public fun address_to_vector(addr: address): vector<u8> {
        use std::bcs;
        bcs::to_bytes(&addr)
    }

    /// Multiplies two fixed-point numbers.
    public fun mul(a: u128, b: u128): u128 {
        if (a == 0 || b == 0) return 0;
        let res = ((a as u256) * (b as u256) + (HALF_SCALE as u256)) / (SCALE as u256);
        (res as u128)
    }

    /// Divides two fixed-point numbers.
    public fun div(a: u128, b: u128): u128 {
        assert!(b != 0, 0);
        let res = ((a as u256) * (SCALE as u256) + (b as u256) / 2) / (b as u256);
        (res as u128)
    }

    /// Multiply a by b then divide by c without intermediate overflow.
    public fun mul_div(a: u128, b: u128, c: u128): u128 {
        assert!(c != 0, 0);
        let res = ((a as u256) * (b as u256)) / (c as u256);
        (res as u128)
    }

    /// Fixed-point square root.
    public fun sqrt(y: u128): u128 {
        if (y == 0) return 0;
        let z = (y + SCALE) / 2;
        let x = y;
        while (z < x) {
            x = z;
            z = (div(y, z) + z) / 2;
        };
        x
    }

    /// Approximation of e^x using Taylor series.
    /// x is passed as I128.
    public fun exp(x: I128): u128 {
        if (x.value == 0) return SCALE;
        if (x.negative) {
            if (x.value > 60 * SCALE) return 0; // e^-60 is tiny
            return div(SCALE, exp(new_i128(x.value, false)))
        };
        if (x.value > 60 * SCALE) return 114200738981505504746342000000000000000; // Cap at a large value near u128 max


        let ux = x.value;
        let res = SCALE + ux; // 1 + x
        let term = ux;
        let i = 2;
        while (i < 20) {
            term = mul_div(term, ux, (i as u128) * SCALE);
            res = res + term;
            if (term < 100) break; // Precision limit
            i = i + 1;
        };

        res
    }

    /// Constants for Gaussian math
    public fun get_scale(): u128 { SCALE }
    public fun get_sqrt_2pi(): u128 { 2506628274631 } // sqrt(2*pi) * 10^12
    public fun get_inv_sqrt_2pi(): u128 { 398942280401 } // 1/sqrt(2*pi) * 10^12
    public fun get_ln2(): u128 { 693147180560 } // ln(2) * 10^12

    /// Natural logarithm approximation using series for ln((1+x)/(1-x))
    /// x should be positive. Returns I128.
    public fun ln(x: u128): I128 {
        assert!(x > 0, 0);
        // ln(x) = ln(y * 2^n) = ln(y) + n * ln(2)
        let n_pos: u64 = 0;
        let n_neg: u64 = 0;
        let y = x;
        while (y > 2 * SCALE) {
            y = y / 2;
            n_pos = n_pos + 1;
        };
        while (y < SCALE) {
            y = y * 2;
            n_neg = n_neg + 1;
        };
        
        // For y in [1, 2), let z = (y-1)/(y+1). z is in [0, 1/3)
        // ln(y) = 2 * (z + z^3/3 + z^5/5 + ...)
        let z = div(y - SCALE, y + SCALE);
        let z2 = mul(z, z);
        let term = z;
        let res = z;
        let i = 3;
        while (i < 15) {
            term = mul(term, z2);
            res = res + term / (i as u128);
            i = i + 2;
        };

        let ln_y = 2 * res;
        let n_ln2_pos = (n_pos as u128) * get_ln2();
        let n_ln2_neg = (n_neg as u128) * get_ln2();
        
        if (n_ln2_pos + ln_y >= n_ln2_neg) {
            new_i128(n_ln2_pos + ln_y - n_ln2_neg, false)
        } else {
            new_i128(n_ln2_neg - (n_ln2_pos + ln_y), true)
        }
    }


    public fun i128_add(a: I128, b: I128): I128 {
        if (a.negative == b.negative) {
            new_i128(a.value + b.value, a.negative)
        } else {
            if (a.value >= b.value) {
                new_i128(a.value - b.value, a.negative)
            } else {
                new_i128(b.value - a.value, b.negative)
            }
        }
    }

    public fun i128_sub(a: I128, b: I128): I128 {
        let neg_b = new_i128(b.value, !b.negative);
        i128_add(a, neg_b)
    }

    spec exp {
        pragma opaque;
    }

    spec sqrt {
        pragma opaque;
    }

    spec ln {
        pragma opaque;
    }
}

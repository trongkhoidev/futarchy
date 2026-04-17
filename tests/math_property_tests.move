#[test_only]
module futarchy_addr::math_property_tests {
    use futarchy_addr::math_utils::{Self as math};
    
    #[test]
    fun test_exp_small_values() {
        let scale = math::get_scale();
        // e^0 = 1
        assert!(math::exp(math::new_i128(0, false)) == scale, 1);
        
        // e^0.000000000001 (tiny x)
        // Correct should remain close to 1 + x
        let tiny_x = math::new_i128(1, false);
        let res = math::exp(tiny_x);
        assert!(res > scale, 2);
        assert!(res == scale + 1, 3); // 1 + 10^-12 approx
        
        // e^0.1 approx 1.105170918076
        let x_0_1 = math::new_i128(100000000000, false);
        let res_0_1 = math::exp(x_0_1);
        let expected_0_1 = 1105170918075; // +/- precision
        assert!(res_0_1 >= expected_0_1 - 1000 && res_0_1 <= expected_0_1 + 1000, 4);
    }

    #[test]
    fun test_exp_negative_values() {
        let scale = math::get_scale();
        // e^-1 approx 0.367879441171
        let neg_one = math::new_i128(scale, true);
        let res = math::exp(neg_one);
        let expected = 367879441171;
        assert!(res >= expected - 1000000 && res <= expected + 1000000, 5); // Allow small margin for series
    }

    #[test]
    fun test_ln_basic() {
        let scale = math::get_scale();
        // ln(1) = 0
        let res_one = math::ln(scale);
        assert!(math::i128_value(res_one) == 0, 6);
        
        // ln(e) = 1 (approx)
        // e approx 2.718281828459
        let e = 2718281828459;
        let res_e = math::ln(e);
        assert!(math::i128_value(res_e) >= scale - 10000000 && math::i128_value(res_e) <= scale + 10000000, 7);
    }
}

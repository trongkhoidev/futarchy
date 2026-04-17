#[test_only]
module futarchy_addr::math_tests {
    use futarchy_addr::math_utils as math;
    use futarchy_addr::gaussian;

    #[test]
    fun test_math_utils() {
        let scale = math::get_scale();
        
        // mul
        assert!(math::mul(scale, scale) == scale, 1);
        assert!(math::mul(scale / 2, scale / 2) == scale / 4, 1);
        
        // div
        assert!(math::div(scale, scale) == scale, 2);
        assert!(math::div(scale, 2 * scale) == scale / 2, 2);
        
        // sqrt
        assert!(math::sqrt(scale) == scale, 3);
        assert!(math::sqrt(4 * scale) == 2 * scale, 3);
        
        // exp
        assert!(math::exp(math::new_i128(0, false)) == scale, 4);
        // e^1 approx 2.71828
        let e1 = math::exp(math::new_i128(scale, false));
        assert!(e1 > 2718000000000 && e1 < 2719000000000, 4);
        
        // ln
        let res_ln_scale = math::ln(scale);
        assert!(math::i128_value(res_ln_scale) == 0, 5);
        let res_ln2 = math::ln(2 * scale);
        let ln2_val = math::i128_value(res_ln2);
        assert!(ln2_val > 693000000000 && ln2_val < 694000000000, 5);
    }

    #[test]
    fun test_gaussian() {
        let scale = math::get_scale();
        
        // CDF(0) = 0.5
        assert!(gaussian::cdf(math::new_i128(0, false)) == scale / 2, 1);
        
        // CDF(1) approx 0.8413
        let cdf1 = gaussian::cdf(math::new_i128(scale, false));
        assert!(cdf1 > 841000000000 && cdf1 < 842000000000, 2);
        
        // CDF(1.96) approx 0.975
        let cdf196 = gaussian::cdf(math::new_i128(1960000000000, false));
        assert!(cdf196 > 974000000000 && cdf196 < 976000000000, 3);
        
        // InvCDF(0.5) = 0
        let inv_cdf05 = gaussian::inv_cdf(scale / 2);
        assert!(math::i128_value(inv_cdf05) == 0, 4);
        
        // InvCDF(0.975) approx 1.96
        let inv_cdf975 = gaussian::inv_cdf(975000000000);
        let val975 = math::i128_value(inv_cdf975);
        assert!(val975 > 1950000000000 && val975 < 1970000000000, 5);
        assert!(!math::i128_negative(inv_cdf975), 5);
        
        // Symmetry
        let p = 100000000000; // 0.1
        let z = gaussian::inv_cdf(p);
        let z_sym = gaussian::inv_cdf(scale - p);
        assert!(math::i128_value(z) == math::i128_value(z_sym), 6);
        assert!(math::i128_negative(z) != math::i128_negative(z_sym), 6);
    }
}

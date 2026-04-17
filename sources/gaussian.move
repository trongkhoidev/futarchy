module futarchy_addr::gaussian {
    use futarchy_addr::math_utils::{Self as math};

    /// Standard Normal PDF: phi(z) = (1/sqrt(2pi)) * e^(-z^2/2)
    public fun pdf(z: math::I128): u128 {
        let abs_z = math::i128_value(z);
        let z2 = math::mul(abs_z, abs_z);
        let neg_z2_half = math::new_i128(z2 / 2, true);
        let exponent = math::exp(neg_z2_half);
        math::mul(math::get_inv_sqrt_2pi(), exponent)
    }

    /// Standard Normal CDF: Phi(z) using Abramowitz & Stegun approximation
    public fun cdf(z: math::I128): u128 {
        let scale = math::get_scale();
        if (math::i128_value(z) == 0) return scale / 2;


        
        let abs_z = math::i128_value(z);
        let is_negative = math::i128_negative(z);
        
        // t = 1 / (1 + p * |z|), p = 0.2316419
        let t = math::div(scale, scale + math::mul(231641900000, abs_z));
        
        let a1 = 319381530000;
        let a2 = 356563782000;
        let a3 = 1781477937000;
        let a4 = 1821255978000;
        let a5 = 1330274429000;
        
        let t2 = math::mul(t, t);
        let t3 = math::mul(t2, t);
        let t4 = math::mul(t3, t);
        let t5 = math::mul(t4, t);
        
        let poly = math::mul(a1, t);
        poly = poly + math::mul(a3, t3);
        poly = poly + math::mul(a5, t5);
        
        let neg_poly = math::mul(a2, t2);
        neg_poly = neg_poly + math::mul(a4, t4);
        
        let res_poly = if (poly > neg_poly) { poly - neg_poly } else { 0 };
        
        let phi_z = pdf(z);
        let prob = scale - math::mul(phi_z, res_poly);
        

        if (is_negative) {
            scale - prob
        } else {
            prob
        }
    }


    /// Standard Normal Inverse CDF (Quantile function)
    /// Using rational approximation for Phi^-1(p)
    public fun inv_cdf(p: u128): math::I128 {
        let scale = math::get_scale();
        let p = if (p == 0) { 1 } else if (p >= scale) { scale - 1 } else { p };


        if (p == scale / 2) return math::new_i128(0, false);

        let p_low = if (p < scale / 2) { p } else { scale - p };
        
        // t = sqrt(-2 * ln(p_low))
        let ln_p = math::ln(p_low);
        let t2 = math::i128_value(ln_p) * 2;
        let t = math::sqrt(t2);
        



        let c0 = 2515517000000;
        let c1 = 802853000000;
        let c2 = 10328000000;
        let d1 = 1432788000000;
        let d2 = 189269000000;
        let d3 = 1308000000;

        // num = c0 + c1*t + c2*t^2
        let num = c0 + math::mul(c1, t) + math::mul(c2, math::mul(t, t));
        // den = 1 + d1*t + d2*t^2 + d3*t^3
        let den = scale + math::mul(d1, t) + math::mul(d2, math::mul(t, t)) + math::mul(d3, math::mul(t, math::mul(t, t)));
        
        let z_val_abs = math::div(num, den);
        


        
        // Rational approximation: z = +/- (t - num/den)
        if (p < scale / 2) {
            // z should be negative
            if (t > z_val_abs) {
                math::new_i128(t - z_val_abs, true)
            } else {
                math::new_i128(z_val_abs - t, false)
            }
        } else {
            // z should be positive
            if (t > z_val_abs) {
                math::new_i128(t - z_val_abs, false)
            } else {
                math::new_i128(z_val_abs - t, true)
            }
        }
    }
}


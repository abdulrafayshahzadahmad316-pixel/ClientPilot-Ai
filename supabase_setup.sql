-- =============================================
-- 1. images table
-- =============================================
CREATE TABLE IF NOT EXISTS images (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    title text NOT NULL,
    url text NOT NULL,
    thumbnail_url text,
    category text NOT NULL,
    is_downloaded boolean DEFAULT false,
    created_at timestamptz DEFAULT now()
);

-- =============================================
-- 2. profiles table + auto-create trigger
-- =============================================
CREATE TABLE IF NOT EXISTS profiles (
    id uuid REFERENCES auth.users PRIMARY KEY,
    is_admin boolean DEFAULT false,
    username text
);

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger AS $$
BEGIN
    INSERT INTO public.profiles (id, username)
    VALUES (new.id, new.raw_user_meta_data->>'username');
    RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE OR REPLACE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- =============================================
-- 3. downloads table
-- =============================================
CREATE TABLE IF NOT EXISTS downloads (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id uuid REFERENCES auth.users NOT NULL,
    image_id uuid REFERENCES images NOT NULL,
    downloaded_at timestamptz DEFAULT now(),
    UNIQUE(user_id, image_id)
);

-- =============================================
-- 4. claim_image RPC (atomic with row locking)
-- =============================================
CREATE OR REPLACE FUNCTION claim_image(p_image_id uuid, p_user_id uuid)
RETURNS TABLE(success boolean, message text)
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
    v_downloaded boolean;
BEGIN
    -- Atomically lock the row: prevents concurrent claims from two users
    SELECT is_downloaded INTO v_downloaded
    FROM images
    WHERE id = p_image_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN QUERY SELECT false::boolean, 'Image not found'::text;
        RETURN;
    END IF;

    IF v_downloaded THEN
        RETURN QUERY SELECT false::boolean, 'This image has already been claimed by another user'::text;
        RETURN;
    END IF;

    -- Record the download
    INSERT INTO downloads (user_id, image_id)
    VALUES (p_user_id, p_image_id);

    -- Mark as claimed so no one else sees it
    UPDATE images SET is_downloaded = true WHERE id = p_image_id;

    RETURN QUERY SELECT true::boolean, 'Image claimed successfully'::text;
EXCEPTION
    WHEN OTHERS THEN
        RETURN QUERY SELECT false::boolean, SQLERRM::text;
END;
$$;

-- =============================================
-- 5. RLS policies
-- =============================================
ALTER TABLE images ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE downloads ENABLE ROW LEVEL SECURITY;

-- images: anyone can view
CREATE POLICY images_select ON images FOR SELECT USING (true);
-- images: only admin can insert/update/delete
CREATE POLICY images_insert ON images FOR INSERT WITH CHECK (
    auth.uid() IN (SELECT id FROM profiles WHERE is_admin = true)
);
CREATE POLICY images_update ON images FOR UPDATE USING (
    auth.uid() IN (SELECT id FROM profiles WHERE is_admin = true)
);
CREATE POLICY images_delete ON images FOR DELETE USING (
    auth.uid() IN (SELECT id FROM profiles WHERE is_admin = true)
);

-- profiles: users can read their own
CREATE POLICY profiles_select ON profiles FOR SELECT USING (auth.uid() = id);

-- downloads: users can read/insert their own
CREATE POLICY downloads_select ON downloads FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY downloads_insert ON downloads FOR INSERT WITH CHECK (auth.uid() = user_id);

-- =============================================
-- 6. credits table
-- =============================================
CREATE TABLE IF NOT EXISTS credits (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id uuid REFERENCES auth.users NOT NULL UNIQUE,
    balance integer DEFAULT 0,
    free_downloads integer DEFAULT 0,
    updated_at timestamptz DEFAULT now()
);

-- =============================================
-- 7. transactions table
-- =============================================
CREATE TABLE IF NOT EXISTS transactions (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id uuid REFERENCES auth.users NOT NULL,
    amount numeric(10,2) NOT NULL,
    currency text DEFAULT 'INR',
    credits_added integer DEFAULT 0,
    type text NOT NULL CHECK (type IN ('credit_purchase', 'subscription', 'referral_bonus', 'image_download')),
    status text DEFAULT 'completed' CHECK (status IN ('pending', 'completed', 'failed', 'refunded')),
    description text,
    created_at timestamptz DEFAULT now()
);

-- =============================================
-- 8. subscriptions table
-- =============================================
CREATE TABLE IF NOT EXISTS subscriptions (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id uuid REFERENCES auth.users NOT NULL UNIQUE,
    tier text NOT NULL CHECK (tier IN ('starter_pro', 'business_pro')),
    status text DEFAULT 'active' CHECK (status IN ('active', 'canceled', 'expired', 'trialing')),
    started_at timestamptz DEFAULT now(),
    expires_at timestamptz,
    stripe_subscription_id text,
    stripe_customer_id text,
    updated_at timestamptz DEFAULT now()
);

-- =============================================
-- 9. referrals table
-- =============================================
CREATE TABLE IF NOT EXISTS referrals (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    referrer_id uuid REFERENCES auth.users NOT NULL,
    referral_code text NOT NULL UNIQUE,
    referred_email text,
    shared_at timestamptz DEFAULT now(),
    credited boolean DEFAULT false,
    credited_at timestamptz
);

-- =============================================
-- RLS for new tables
-- =============================================
ALTER TABLE credits ENABLE ROW LEVEL SECURITY;
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE referrals ENABLE ROW LEVEL SECURITY;

-- credits: users can read their own
CREATE POLICY credits_select ON credits FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY credits_insert ON credits FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY credits_update ON credits FOR UPDATE USING (auth.uid() = user_id);

-- transactions: users can read their own
CREATE POLICY transactions_select ON transactions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY transactions_insert ON transactions FOR INSERT WITH CHECK (auth.uid() = user_id);

-- subscriptions: users can read their own
CREATE POLICY subscriptions_select ON subscriptions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY subscriptions_insert ON subscriptions FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY subscriptions_update ON subscriptions FOR UPDATE USING (auth.uid() = user_id);

-- referrals: users can read their own
CREATE POLICY referrals_select ON referrals FOR SELECT USING (auth.uid() = referrer_id);
CREATE POLICY referrals_insert ON referrals FOR INSERT WITH CHECK (auth.uid() = referrer_id);

-- =============================================
-- 10. auto-create credits row on user signup
-- =============================================
CREATE OR REPLACE FUNCTION public.handle_new_user_credits()
RETURNS trigger AS $$
BEGIN
    INSERT INTO public.credits (user_id, balance, free_downloads)
    VALUES (new.id, 0, 5);
    RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created_credits ON auth.users;
CREATE TRIGGER on_auth_user_created_credits
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user_credits();

-- =============================================
-- 11. RPC: deduct credit for AI generation
-- =============================================
CREATE OR REPLACE FUNCTION deduct_credit(p_user_id uuid, p_cost integer DEFAULT 1)
RETURNS TABLE(success boolean, new_balance integer)
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
    v_balance integer;
BEGIN
    SELECT balance INTO v_balance
    FROM credits
    WHERE user_id = p_user_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN QUERY SELECT false::boolean, 0::integer;
        RETURN;
    END IF;

    IF v_balance < p_cost THEN
        RETURN QUERY SELECT false::boolean, v_balance::integer;
        RETURN;
    END IF;

    UPDATE credits SET balance = balance - p_cost, updated_at = now()
    WHERE user_id = p_user_id;

    INSERT INTO transactions (user_id, amount, credits_added, type, description)
    VALUES (p_user_id, 0, -p_cost, 'image_download', 'AI generation');

    RETURN QUERY SELECT true::boolean, (v_balance - p_cost)::integer;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- 12. RPC: add referral bonus
-- =============================================
CREATE OR REPLACE FUNCTION add_referral_bonus(p_user_id uuid, p_referral_code text)
RETURNS TABLE(success boolean)
LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    UPDATE credits SET free_downloads = free_downloads + 5, updated_at = now()
    WHERE user_id = p_user_id;

    UPDATE referrals SET credited = true, credited_at = now()
    WHERE referral_code = p_referral_code AND referrer_id = p_user_id;

    INSERT INTO transactions (user_id, amount, credits_added, type, description)
    VALUES (p_user_id, 0, 5, 'referral_bonus', 'Referral bonus - 5 free downloads');

    RETURN QUERY SELECT true::boolean;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- AUDOPIX: Credits + User API Keys Migration
-- Run this in Supabase SQL Editor
-- ============================================

-- 1. CREDITS TABLE
CREATE TABLE IF NOT EXISTS public.credits (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE UNIQUE NOT NULL,
  balance INT DEFAULT 0 NOT NULL,
  free_downloads INT DEFAULT 3 NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 2. USER API KEYS TABLE (Hugging Face etc.)
CREATE TABLE IF NOT EXISTS public.user_api_keys (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE UNIQUE NOT NULL,
  huggingface_token TEXT,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3. TRANSACTIONS TABLE
CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  type TEXT NOT NULL DEFAULT 'purchase',
  credits_added INT DEFAULT 0 NOT NULL,
  description TEXT,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 4. DEDUCT CREDIT RPC FUNCTION
CREATE OR REPLACE FUNCTION public.deduct_credit(p_user_id UUID, p_cost INT)
RETURNS VOID AS $$
BEGIN
  INSERT INTO public.credits (user_id, balance, free_downloads)
  VALUES (p_user_id, 0, GREATEST(0, 3 - p_cost))
  ON CONFLICT (user_id) DO UPDATE SET
    balance = GREATEST(0, public.credits.balance - p_cost),
    updated_at = now();
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 5. ADD CREDIT RPC FUNCTION
CREATE OR REPLACE FUNCTION public.add_credit(p_user_id UUID, p_amount INT, p_description TEXT DEFAULT 'Credit added')
RETURNS VOID AS $$
BEGIN
  INSERT INTO public.credits (user_id, balance, free_downloads)
  VALUES (p_user_id, p_amount, 3)
  ON CONFLICT (user_id) DO UPDATE SET
    balance = public.credits.balance + p_amount,
    updated_at = now();

  INSERT INTO public.transactions (user_id, type, credits_added, description)
  VALUES (p_user_id, 'credit_add', p_amount, p_description);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 6. AUTO-CREATE CREDITS ON SIGNUP
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.credits (user_id, balance, free_downloads)
  VALUES (NEW.id, 0, 3)
  ON CONFLICT DO NOTHING;

  INSERT INTO public.user_api_keys (user_id)
  VALUES (NEW.id)
  ON CONFLICT DO NOTHING;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 7. RLS POLICIES
ALTER TABLE public.credits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_api_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;

-- Credits: users can only read their own
CREATE POLICY "Users read own credits" ON public.credits
  FOR SELECT USING (auth.uid() = user_id);

-- API Keys: users can only read/update their own
CREATE POLICY "Users read own api keys" ON public.user_api_keys
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users update own api keys" ON public.user_api_keys
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Users insert own api keys" ON public.user_api_keys
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Transactions: users can only read their own
CREATE POLICY "Users read own transactions" ON public.transactions
  FOR SELECT USING (auth.uid() = user_id);

-- 8. BACKFILL existing users who don't have credits
INSERT INTO public.credits (user_id, balance, free_downloads)
SELECT id, 0, 3 FROM auth.users
WHERE id NOT IN (SELECT user_id FROM public.credits)
ON CONFLICT DO NOTHING;

INSERT INTO public.user_api_keys (user_id)
SELECT id FROM auth.users
WHERE id NOT IN (SELECT user_id FROM public.user_api_keys)
ON CONFLICT DO NOTHING;

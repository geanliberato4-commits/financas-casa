-- Finanças da Casa: carteira Empresa (rode uma vez no SQL Editor do projeto financas-casa)
alter table public.fin_lancamentos add column if not exists carteira text not null default 'pessoal';
alter table public.fin_lancamentos drop constraint if exists fin_lancamentos_carteira_check;
alter table public.fin_lancamentos add constraint fin_lancamentos_carteira_check check (carteira in ('pessoal','empresa'));
alter table public.fin_lancamentos drop constraint if exists fin_lancamentos_tipo_check;
alter table public.fin_lancamentos add constraint fin_lancamentos_tipo_check check (tipo in ('entrada','saida','reserva','retirada'));

alter table public.fin_fixas add column if not exists carteira text not null default 'pessoal';
alter table public.fin_fixas drop constraint if exists fin_fixas_carteira_check;
alter table public.fin_fixas add constraint fin_fixas_carteira_check check (carteira in ('pessoal','empresa'));
alter table public.fin_fixas drop constraint if exists fin_fixas_tipo_check;
alter table public.fin_fixas add constraint fin_fixas_tipo_check check (tipo in ('entrada','saida','retirada'));

alter table public.fin_config add column if not exists empresa jsonb not null default '{}'::jsonb;

create or replace function public.fin_gerar_fixas() returns int
language plpgsql security invoker set search_path = public as $$
declare
  f record; m date; d date; ult int; n int := 0; rc int;
  cur date := date_trunc('month', (now() at time zone 'America/Sao_Paulo'))::date;
begin
  for f in select * from public.fin_fixas where conta_id = (select auth.uid()) and ativa loop
    m := greatest(f.inicio, coalesce((f.ultimo_mes + interval '1 month')::date, f.inicio));
    while m <= cur loop
      ult := extract(day from (m + interval '1 month' - interval '1 day'))::int;
      d := m + (least(f.dia, ult) - 1);
      insert into public.fin_lancamentos (conta_id, tipo, valor, categoria, descricao, data, quem, fixa_id, fixa_mes, carteira)
      values (f.conta_id, f.tipo, f.valor, f.categoria, f.descricao, d, f.quem, f.id, to_char(m,'YYYY-MM'), f.carteira)
      on conflict (fixa_id, fixa_mes) do nothing;
      get diagnostics rc = row_count; n := n + rc;
      m := (m + interval '1 month')::date;
    end loop;
    if f.inicio <= cur then
      update public.fin_fixas set ultimo_mes = cur where id = f.id and (ultimo_mes is null or ultimo_mes < cur);
    end if;
  end loop;
  return n;
end $$;

select 'pronto' as resultado;

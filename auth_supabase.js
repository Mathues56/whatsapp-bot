import { initAuthCreds, BufferJSON } from '@whiskeysockets/baileys';

export const useSupabaseAuthState = async (supabase, clienteId) => {
  
  // 1. Função para SALVAR dados no banco
  const writeData = async (dados, idDaCredencial) => {
    // O WhatsApp usa arquivos binários (Buffers). Isso converte eles para JSON limpo pro Supabase aceitar.
    const dadosEmJson = JSON.parse(JSON.stringify(dados, BufferJSON.replacer));
    
    await supabase
      .from('whatsapp_sessoes')
      .upsert({
        cliente_id: clienteId,
        credencial_id: idDaCredencial,
        credencial_dados: dadosEmJson
      }, { onConflict: 'cliente_id, credencial_id' }); // Se já existir, ele atualiza em vez de duplicar
  };

  // 2. Função para LER dados do banco
  const readData = async (idDaCredencial) => {
    const { data } = await supabase
      .from('whatsapp_sessoes')
      .select('credencial_dados')
      .eq('cliente_id', clienteId)
      .eq('credencial_id', idDaCredencial)
      .single();

    if (data && data.credencial_dados) {
      // Pega o JSON do Supabase e converte de volta para o formato que o WhatsApp entende
      return JSON.parse(JSON.stringify(data.credencial_dados), BufferJSON.reviver);
    }
    return null;
  };

  // 3. Função para APAGAR dados do banco (quando o WhatsApp recicla chaves de segurança)
  const removeData = async (idDaCredencial) => {
    await supabase
      .from('whatsapp_sessoes')
      .delete()
      .eq('cliente_id', clienteId)
      .eq('credencial_id', idDaCredencial);
  };

  // Puxa as credenciais principais ou cria novas se for o primeiro login do cliente
  let creds = await readData('creds');
  if (!creds) {
    creds = initAuthCreds();
    await writeData(creds, 'creds');
  }

  // Devolve o objeto exato que o Baileys precisa para funcionar
  return {
    state: {
      creds,
      keys: {
        get: async (type, ids) => {
          const data = {};
          await Promise.all(
            ids.map(async (id) => {
              let value = await readData(`${type}-${id}`);
              if (value) data[id] = value;
            })
          );
          return data;
        },
        set: async (data) => {
          const tasks = [];
          for (const category in data) {
            for (const id in data[category]) {
              const value = data[category][id];
              const key = `${category}-${id}`;
              if (value) {
                tasks.push(writeData(value, key)); // Atualiza a chave
              } else {
                tasks.push(removeData(key)); // Apaga a chave se ela expirou
              }
            }
          }
          await Promise.all(tasks); // Roda tudo ao mesmo tempo para ser super rápido
        }
      }
    },
    saveCreds: () => writeData(creds, 'creds')
  };
};
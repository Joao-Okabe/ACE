<?php

class AlunoAPIModel extends Model 
{
    public function historicoV1(array $aluno): array
    {
        $stmt = $this->pdo->prepare("
                SELECT DISTINCT
                    p.cd_partida,
                    p.status,
                    p.inicio_agendado,
                    ip.inicio_em,
                    ip.fim_em,
                    ip.local_partida,
                    c.cd_competicao,
                    c.nm_competicao,
                    t.cd_time,
                    t.nm_time,
                    pp.origem,
                    CASE WHEN cf.cd_vencedor = pp.cd_time THEN 'VITORIA'
                         WHEN cf.cd_vencedor IS NULL THEN NULL
                         ELSE 'DERROTA' END AS resultado
                FROM participante_partida pp
                JOIN partida p ON p.cd_partida = pp.cd_partida
                LEFT JOIN info_partida ip ON ip.cd_partida = p.cd_partida
                LEFT JOIN competicao c ON c.cd_competicao = p.cd_competicao
                LEFT JOIN confronto cf ON cf.cd_confronto = p.cd_confronto
                LEFT JOIN time t ON t.cd_time = pp.cd_time
                WHERE pp.cd_usuario = :usuario
                ORDER BY p.inicio_agendado DESC NULLS LAST, p.cd_partida DESC
            "
        );
        $stmt->execute([
            ':usuario' => $aluno['cd_usuario']
        ]);
        return $stmt->fetchColumn();
    }

    public function estatisticasV1(int $id): void
    {

    }

    public function exigirAcessoLeitura(): void
    {

    }
}


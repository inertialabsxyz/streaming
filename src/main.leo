import credits.aleo;
import token_registry.aleo;

// The 'streaming' program.
program streaming.aleo {
    // This is the constructor for the program.
    // The constructor allows you to manage program upgrades.
    // It is called when the program is deployed or upgraded.
    // It is currently configured to **prevent** upgrades.
    // Other configurations include:
    //  - @admin(address="aleo1...")
    //  - @checksum(mapping="credits.aleo/fixme", key="0field")
    //  - @custom
    // For more information, please refer to the documentation: `https://docs.leo-lang.org/guides/upgradability`
    @noupgrade
    async constructor() {}

    // A receipt for the stream created
    record Receipt {
        // The owner of the stream
        owner: address,
        // id of stream
        id: field,
    }

    record Stream {
        id: field,
        // The destination of the stream
        owner: address,
        // The amount
        amount: u128,
        // Per second
        per_block: u64,
        // Last update
        last_update: u32,
        token_id: field,
    }

    mapping streams: field => u32;

    async transition create_stream(id: field, token: token_registry.aleo/Token, amount: u128, per_block: u64, destination: address, last_update: u32) -> (Stream, Receipt, token_registry.aleo/Token, Future) {        
        assert(amount > 0);
        assert(per_block > 0);
        assert(destination != self.signer);

        // Transfer amount to contract
        let (remaining, f) = token_registry.aleo/transfer_private_to_public(self.address, amount, token);
        
        return (
            Stream {
                id: id,
                owner: destination,
                amount: amount,
                per_block: per_block,
                last_update: last_update,
                token_id: token.token_id,
            }, 
            Receipt {
                owner: self.signer,
                id: id,
            },
            remaining,
            async {
                f.await();
                assert(last_update == block.height);
                assert(!streams.contains(id));
                streams.set(id, 0u32);
            }
        );
    }

    async transition withdraw_from_stream(stream: Stream, block_number: u32) -> (Stream, Future) {
        assert(stream.per_block > 0);
        assert(stream.amount > 0);
        assert(stream.last_update > 0);

        let last_update = stream.last_update;
        let (amount_to_pay, amount_remaining) = calculate_amount(stream.amount, stream.per_block, block_number - stream.last_update);

        let (remaining, f) = token_registry.aleo/transfer_public_to_private(stream.token_id, stream.owner, amount_to_pay, true);

        return (
            Stream {
                id: stream.id,
                owner: stream.owner,
                amount: amount_remaining,
                per_block: stream.per_block,
                last_update: block_number,
                token_id: stream.token_id,
            }, async {
                f.await();
                // block number not in future
                assert(block.height >= block_number);
                // Last update of stream isn't passed what is requested
                assert(last_update <= block_number);
            }
        );
    }

    function calculate_amount(amount: u128, per_block: u64, blocks: u32) -> (u128, u128) {
        let amount_to_pay = (per_block * blocks as u64) as u128;
        let amount_remaining = amount - amount_to_pay;
        return (amount_to_pay, amount_remaining);
    }

    async transition cancel_stream_with_receipt(receipt: Receipt) -> Future {
        return f_cancel_stream(receipt.id);
    }

    async transition cancel_stream(stream: Stream) -> Future {
        return f_cancel_stream(stream.id);
    }

    async function f_cancel_stream(id: field) {
        assert(!streams.contains(id));
        streams.set(id, block.height);
    }
}

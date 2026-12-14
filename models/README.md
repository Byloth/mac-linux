# Models

Data that belongs to one model only. The programs in [`services/`](../services) are meant to be generic; what
depends on a machine's transducers and panels lives here, one directory per model identifier
(`cat /sys/class/dmi/id/product_name`).

| Model | Contents |
| --- | --- |
| [`macbookpro11-5`](macbookpro11-5) | speaker equalisation |
